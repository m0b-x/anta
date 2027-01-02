import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/picker_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/time_pad_sheet.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/painted_color.dart';
import 'support/window_guidelines.dart';

/// The time pad as the Mac has it: a small window beside its row, with keys for
/// the pointer and the keyboard for the time. What the pad answers is
/// `time_pad_sheet_test.dart`'s, and the phone's sizes stand here beside the
/// Mac's.
void main() {
  late AppDatabase db;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder digit(int value) => byId(SemanticsIds.timePadDigit(value));
  late final popover = byId(SemanticsIds.popover);

  /// The row that opens the pad, and a press of it.
  Future<_Answer> open(
    WidgetTester tester, {
    int initialMinute = 9 * 60,
    bool use24h = true,
    bool hasAnchor = true,
    TimePadCaption? caption,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool byKey = false,
    bool dark = false,
    Alignment at = Alignment.topLeft,
  }) async {
    final answer = _Answer();
    final theme = dark ? AppTheme.dark() : AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            alwaysUse24HourFormat: use24h,
            textScaler: TextScaler.linear(zoom),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: at,
            child: SizedBox(
              width: 300,
              child: FormPickerRow(
                label: 'open',
                onOpen: (anchor) async {
                  answer.value = await TimePadSheet.pick(
                    anchor,
                    anchor: hasAnchor ? anchor : null,
                    initialMinute: initialMinute,
                    title: AppLocalizations.of(anchor)!.eventStartTime,
                    caption: caption,
                  );
                  answer.times++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    if (byKey) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    } else {
      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    }
    await tester.pumpAndSettle();
    return answer;
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? with_,
  }) async {
    if (with_ != null) await tester.sendKeyDownEvent(with_);
    await tester.sendKeyEvent(key);
    if (with_ != null) await tester.sendKeyUpEvent(with_);
    await tester.pump();
  }

  const digits = [
    LogicalKeyboardKey.digit0,
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];

  Future<void> type(WidgetTester tester, String time) async {
    for (final digit in time.split('')) {
      await press(tester, digits[int.parse(digit)]);
    }
  }

  Future<void> click(WidgetTester tester, String id) async {
    await tester.tap(byId(id), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(1000, 700), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  /// Whether the keys are in the control [id] names.
  bool hasKeys(String id) {
    final context = FocusManager.instance.primaryFocus!.context! as Element;
    return find
        .descendant(
          of: byId(id),
          matching: find.byElementPredicate((element) => element == context),
        )
        .evaluate()
        .isNotEmpty;
  }

  bool isOnRow(WidgetTester tester) =>
      Focus.of(tester.element(find.text('open'))).hasPrimaryFocus;

  Future<void> tabTo(WidgetTester tester, String id) async {
    for (var tab = 0; tab < 25 && !hasKeys(id); tab++) {
      await press(tester, LogicalKeyboardKey.tab);
    }
    // What a button shows of the keys fades in.
    await tester.pumpAndSettle();
    expect(hasKeys(id), isTrue, reason: 'Tab reaches $id');
  }

  Material material(WidgetTester tester, String id) => tester.widget(
    find.descendant(of: byId(id), matching: find.byType(Material)).first,
  );
  BorderSide lineOf(WidgetTester tester, String id) =>
      (material(tester, id).shape! as OutlinedBorder).side;

  Finder textIn(String id, String text) =>
      find.descendant(of: byId(id), matching: find.text(text));
  RenderParagraph drawn(WidgetTester tester, String id, String text) =>
      tester.renderObject(
        find.descendant(of: textIn(id, text), matching: find.byType(RichText)),
      );

  group('its sizes', () {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets('are the Mac\'s in a window of ${surface.width.toInt()} × '
          '${surface.height.toInt()}, where the keys are no share of its '
          'height', (tester) async {
        useMacLayout(tester, surface: surface);
        await open(tester, use24h: false);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(popover).width, 320);

        for (final id in [
          SemanticsIds.timePadHour,
          SemanticsIds.timePadMinute,
        ]) {
          expect(tester.getSize(byId(id)), const Size(72, 52));
        }
        expect(
          drawn(tester, SemanticsIds.timePadMinute, '00').text.style!.fontSize,
          30,
        );
        // In the middle of the window, for what stands at its two ends is as
        // wide.
        expect(
          tester.getCenter(byId(SemanticsIds.timePadBackspace)).dx,
          tester.getRect(popover).right - 16 - 14,
        );

        final one = tester.getRect(digit(1));
        expect(one.height, 36);
        expect(tester.getRect(digit(2)).left - one.right, closeTo(6, 0.01));
        expect(tester.getRect(digit(4)).top - one.bottom, 6);
        expect(
          tester.getRect(byId(SemanticsIds.timePadAm)).bottom + 16,
          tester.getRect(popover).bottom,
          reason: 'all of it stands in the window',
        );
        for (final (id, label) in [
          (SemanticsIds.timePadDigit(1), '1'),
          (SemanticsIds.timePadHalfPast, ':30'),
          (SemanticsIds.timePadPm, 'PM'),
        ]) {
          final style = drawn(tester, id, label).text.style!;
          expect((style.fontSize, style.fontWeight), (17, FontWeight.w500));
          expect(
            (material(tester, id).shape! as RoundedRectangleBorder)
                .borderRadius,
            BorderRadius.circular(10),
          );
        }

        await type(tester, '1');
        final caret = find.descendant(
          of: byId(SemanticsIds.timePadHour),
          matching: find.byType(Container),
        );
        // 3 before it.
        expect(tester.getSize(caret), const Size(5, 28));
      });
    }

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('hold at 2.0 in ${locale.languageCode}', (tester) async {
        useMacLayout(tester);
        await open(
          tester,
          use24h: false,
          locale: locale,
          zoom: 2,
          caption: TimePadCaptions.endsAfter(
            lookupAppLocalizations(locale),
            90,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(digit(1)).height, 36);
        expect(
          drawn(tester, SemanticsIds.timePadDigit(1), '1').textScaler.scale(1),
          1.34,
        );
        expect(
          tester.getSize(byId(SemanticsIds.timePadHour)),
          const Size(72, 52),
        );
        await type(tester, '130');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('leave the whole pad within reach at 2.0 in the smallest '
        'window', (tester) async {
      useMacLayout(tester, surface: const Size(700, 480));
      await open(
        tester,
        use24h: false,
        zoom: 2,
        caption: TimePadCaptions.endsAfter(
          lookupAppLocalizations(const Locale('en')),
          90,
        ),
      );
      await type(tester, '130');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(popover).height, lessThanOrEqualTo(464));
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'PM'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(byId(SemanticsIds.timePadPm)).bottom,
        lessThanOrEqualTo(tester.getRect(popover).bottom),
      );
    });

    testWidgets('keep the pad in the window beside a row at its bottom edge', (
      tester,
    ) async {
      useMacLayout(tester);
      await open(tester, use24h: false, at: Alignment.bottomLeft);
      final row = tester.getRect(find.byType(FormPickerRow));
      expect(row.bottom, 800);
      expect(tester.getRect(popover).bottom, 800 - 8);
      expect(tester.getRect(popover).left, row.right + 8);
    });

    testWidgets('are the phone\'s on the phone', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, zoom: 2);
      expect(
        tester.getSize(byId(SemanticsIds.timePadHour)),
        const Size(100, 84),
      );
      expect(
        drawn(tester, SemanticsIds.timePadMinute, '00').text.style!.fontSize,
        45,
      );
      final one = tester.getRect(digit(1));
      expect(one.height, closeTo(780 * 0.068, 0.01));
      expect(tester.getRect(digit(2)).left - one.right, closeTo(8, 0.01));
      expect(tester.getRect(digit(4)).top - one.bottom, closeTo(8, 0.01));
      final key = drawn(tester, SemanticsIds.timePadDigit(1), '1');
      expect(key.text.style!.fontSize, 28);
      expect(key.textScaler.scale(1), 1.4);
      for (final id in [
        SemanticsIds.timePadDigit(1),
        SemanticsIds.timePadHour,
      ]) {
        expect(
          (material(tester, id).shape! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(16),
        );
      }
      expect(
        tester.widget<Icon>(find.byIcon(Icons.backspace_outlined)).size,
        isNull,
      );
      expect(tester.getSize(find.byIcon(Icons.backspace_outlined)).width, 24);
      await type(tester, '1');
      final caret = find.descendant(
        of: byId(SemanticsIds.timePadHour),
        matching: find.byType(Container),
      );
      expect(tester.getSize(caret), const Size(6, 44));
    });
  });

  group('typed', () {
    testWidgets('the last digit of a whole time closes it', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await type(tester, '183');
      expect(answer.times, 0);
      await type(tester, '0');
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, 18 * 60 + 30));
      expect(popover, findsNothing);
    });

    testWidgets('a colon goes to the minutes and ⌫ takes a digit back', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await type(tester, '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.semicolon, character: ':');
      await type(tester, '3');
      await press(tester, LogicalKeyboardKey.backspace);
      await type(tester, '45');
      await tester.pumpAndSettle();
      expect(answer.value, 60 + 45);
    });

    testWidgets('a digit that makes no time is not taken', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await type(tester, '27');
      expect(textIn(SemanticsIds.timePadHour, '2'), findsOneWidget);
      await type(tester, '3');
      await type(tester, '9');
      await type(tester, '59');
      await tester.pumpAndSettle();
      expect(answer.value, 23 * 60 + 59);
    });

    testWidgets('on 12 hours A and P choose the half of the day, and close it '
        'once it waits for that alone', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester, use24h: false);
      await press(tester, LogicalKeyboardKey.keyP);
      await type(tester, '130');
      await tester.pumpAndSettle();
      expect(answer.value, 13 * 60 + 30);

      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await type(tester, '130');
      await tester.pumpAndSettle();
      expect(answer.times, 1);
      expect(find.text('AM or PM?'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (2, 60 + 30));
    });

    testWidgets('on 24 hours A and P are no keys of it, and it has no row for '
        'them', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester, initialMinute: 14 * 60);
      expect(byId(SemanticsIds.timePadAm), findsNothing);
      for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyP]) {
        await press(tester, key);
        expect(textIn(SemanticsIds.timePadHour, '14'), findsOneWidget);
      }
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(answer.value, 14 * 60);
    });

    testWidgets('a key that is held is one press, ⌫ apart', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.digit1);
      for (var repeat = 0; repeat < 4; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.digit1);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      expect(answer.times, 0);
      expect(textIn(SemanticsIds.timePadHour, '1'), findsOneWidget);

      await type(tester, '83');
      expect(textIn(SemanticsIds.timePadHour, '18'), findsOneWidget);
      expect(textIn(SemanticsIds.timePadMinute, '3'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      for (var repeat = 0; repeat < 4; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(textIn(SemanticsIds.timePadHour, '18'), findsNothing);
    });

    testWidgets('on a phone\'s keyboard a digit that is held is typed on', (
      tester,
    ) async {
      final answer = await open(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.digit1);
      for (var repeat = 0; repeat < 3; repeat++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.digit1);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      expect(answer.value, 11 * 60 + 11);
    });

    for (final modifier in [
      LogicalKeyboardKey.meta,
      LogicalKeyboardKey.control,
      LogicalKeyboardKey.alt,
    ]) {
      testWidgets('nothing is with ${modifier.keyLabel} held', (tester) async {
        useMacLayout(tester);
        final answer = await open(tester, use24h: false);
        for (final key in [
          LogicalKeyboardKey.keyP,
          LogicalKeyboardKey.keyA,
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
        ]) {
          await press(tester, key, with_: modifier);
        }
        expect(textIn(SemanticsIds.timePadHour, '9'), findsOneWidget);
        await type(tester, '12');
        await press(tester, LogicalKeyboardKey.backspace, with_: modifier);
        await type(tester, '30');
        await tester.pumpAndSettle();
        expect(
          find.text('AM or PM?'),
          findsOneWidget,
          reason: 'no half was chosen, and ⌫ took nothing',
        );
        await press(tester, LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(answer.value, 12 * 60 + 30);
      });
    }

    testWidgets('A is AM on a phone\'s keyboard whatever is held', (
      tester,
    ) async {
      final answer = await open(tester, use24h: false);
      await type(tester, '130');
      await press(
        tester,
        LogicalKeyboardKey.keyA,
        with_: LogicalKeyboardKey.control,
      );
      await tester.pumpAndSettle();
      expect(answer.value, 60 + 30);
    });
  });

  testWidgets(':00 and :30 are one click', (tester) async {
    useMacLayout(tester);
    final answer = await open(tester, initialMinute: 9 * 60 + 15);
    await click(tester, SemanticsIds.timePadHalfPast);
    expect((answer.times, answer.value), (1, 9 * 60 + 30));
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await click(tester, SemanticsIds.timePadOnTheHour);
    expect((answer.times, answer.value), (2, 9 * 60));
  });

  group('the keyboard\'s focus', () {
    testWidgets('comes to the pad and not to a control, and goes back to the '
        'row', (tester) async {
      useMacLayout(tester);
      await open(tester);
      for (final id in [SemanticsIds.timePadCancel, SemanticsIds.timePadHour]) {
        expect(hasKeys(id), isFalse);
      }
      await press(tester, LogicalKeyboardKey.tab);
      expect(hasKeys(SemanticsIds.timePadCancel), isTrue);

      // Round once: each stop is a control.
      for (var tab = 0; tab < 17; tab++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(
          FocusManager.instance.primaryFocus!.context!
              .findAncestorWidgetOfExactType<InkWell>(),
          isNotNull,
          reason: 'after $tab',
        );
      }

      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(isOnRow(tester), isTrue);
    });

    testWidgets('goes back to the row after Done and after a click outside', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await click(tester, SemanticsIds.timePadDone);
      expect((answer.times, answer.value), (1, 9 * 60));
      expect(isOnRow(tester), isTrue);

      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(isOnRow(tester), isFalse);
      await type(tester, '18');
      await clickOutside(tester);
      expect((answer.times, answer.value), (2, 18 * 60));
      expect(isOnRow(tester), isTrue);
    });

    testWidgets('on ✕ or ⌫ leaves ↩ what it is, Done', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await type(tester, '7');
      await tabTo(tester, SemanticsIds.timePadCancel);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, 7 * 60));

      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await type(tester, '18');
      await tabTo(tester, SemanticsIds.timePadBackspace);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (2, 18 * 60));
    });

    testWidgets('on a key, Space presses it and ↩ is Done', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await tabTo(tester, SemanticsIds.timePadDigit(7));
      await press(tester, LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(answer.times, 0);
      expect(textIn(SemanticsIds.timePadHour, '07'), findsOneWidget);

      // The 7 is off in the minutes, and the pad has the keys still.
      await type(tester, '4');
      expect(textIn(SemanticsIds.timePadMinute, '4'), findsOneWidget);

      await tabTo(tester, SemanticsIds.timePadDigit(2));
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, 7 * 60 + 40));
    });

    testWidgets('has a line of 2 in the text\'s colour, clear of what has it, '
        'and nothing else has one', (tester) async {
      useMacLayout(tester);
      await open(tester, use24h: false);
      final scheme = AppTheme.lightScheme;
      final accent = BorderSide(color: scheme.primary, width: 2);
      final clear = BorderSide(
        color: scheme.onSurface,
        width: 2,
        strokeAlign: 3,
      );

      /// The controls of the pad with the line of the keys: never but one.
      List<String> withKeys() => [
        for (final id in [
          SemanticsIds.timePadHour,
          SemanticsIds.timePadMinute,
          SemanticsIds.timePadBackspace,
          for (var digit = 0; digit < 10; digit++)
            SemanticsIds.timePadDigit(digit),
          SemanticsIds.timePadOnTheHour,
          SemanticsIds.timePadHalfPast,
          SemanticsIds.timePadAm,
          SemanticsIds.timePadPm,
        ])
          if (lineOf(tester, id) == clear) id,
      ];

      expect(withKeys(), isEmpty);
      expect(lineOf(tester, SemanticsIds.timePadDigit(5)), BorderSide.none);
      await tabTo(tester, SemanticsIds.timePadDigit(5));
      expect(withKeys(), [SemanticsIds.timePadDigit(5)]);

      // The hour is what is typed into; the minutes are not.
      expect(lineOf(tester, SemanticsIds.timePadHour), accent);
      await tabTo(tester, SemanticsIds.timePadHour);
      expect(withKeys(), [SemanticsIds.timePadHour]);
      expect(
        lineOf(tester, SemanticsIds.timePadMinute).color,
        Colors.transparent,
      );
      await tabTo(tester, SemanticsIds.timePadMinute);
      expect(withKeys(), [SemanticsIds.timePadMinute]);

      // The keys on the hour, the digits to the minutes.
      await tester.sendKeyEvent(LogicalKeyboardKey.semicolon, character: ':');
      await tester.pumpAndSettle();
      await tabTo(tester, SemanticsIds.timePadHour);
      expect(withKeys(), [SemanticsIds.timePadHour]);
      expect(lineOf(tester, SemanticsIds.timePadMinute), accent);
      await type(tester, '3');
      await tabTo(tester, SemanticsIds.timePadBackspace);
      expect(withKeys(), [SemanticsIds.timePadBackspace]);
      await press(tester, LogicalKeyboardKey.backspace);

      await tabTo(tester, SemanticsIds.timePadPm);
      expect(withKeys(), [SemanticsIds.timePadPm]);
      await press(tester, LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(material(tester, SemanticsIds.timePadPm).color, scheme.primary);
      expect(lineOf(tester, SemanticsIds.timePadPm), clear);
      await press(tester, LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(lineOf(tester, SemanticsIds.timePadPm), BorderSide.none);

      // The half the pad would take has an accent line of its own.
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await type(tester, '7');
      await tester.pumpAndSettle();
      expect(lineOf(tester, SemanticsIds.timePadAm), accent);
      await tabTo(tester, SemanticsIds.timePadAm);
      expect(withKeys(), [SemanticsIds.timePadAm]);
    });
  });

  testWidgets('a control with the keys has no grey under its line', (
    tester,
  ) async {
    Color? fill(String id, WidgetState state) => tester
        .widget<InkWell>(
          find.descendant(of: byId(id), matching: find.byType(InkWell)),
        )
        .overlayColor!
        .resolve({state});
    const controls = [
      SemanticsIds.timePadHour,
      SemanticsIds.timePadMinute,
      SemanticsIds.timePadBackspace,
      SemanticsIds.timePadOnTheHour,
      SemanticsIds.timePadAm,
      SemanticsIds.timePadPm,
    ];
    useMacLayout(tester);
    await open(tester, use24h: false);
    for (final id in [...controls, SemanticsIds.timePadDigit(5)]) {
      expect(fill(id, WidgetState.focused), Colors.transparent, reason: id);
      expect(fill(id, WidgetState.hovered)!.a, greaterThan(0), reason: id);
      expect(fill(id, WidgetState.pressed)!.a, greaterThan(0), reason: id);
    }
    final ground = tester.getRect(digit(5)).centerLeft + const Offset(8, 0);
    final atRest = await paintedColor(tester, ground);
    await tabTo(tester, SemanticsIds.timePadDigit(5));
    expect(await paintedColor(tester, ground), isSameColorAs(atRest));
  });

  testWidgets('a key of the phone\'s keeps Material\'s fill for the keys', (
    tester,
  ) async {
    await open(tester);
    final overlay = tester
        .widget<InkWell>(
          find.descendant(of: digit(5), matching: find.byType(InkWell)),
        )
        .overlayColor!;
    expect(
      overlay.resolve({WidgetState.focused}),
      isSameColorAs(AppTheme.lightScheme.onSurface.withValues(alpha: 0.1)),
    );
  });

  test('the half it would take is as faint as 4.5 : 1 lets it be', () {
    double contrast(ColorScheme scheme, double alpha) =>
        MarkerContrast.contrastRatio(
          Color.alphaBlend(
            scheme.onSurface.withValues(alpha: alpha),
            scheme.pageGround,
          ).computeLuminance(),
          scheme.pageGround.computeLuminance(),
        );
    double weakest(double alpha) => [
      for (final scheme in [AppTheme.lightScheme, AppTheme.darkScheme])
        contrast(scheme, alpha),
    ].reduce(math.min);
    expect(PickerMetrics.timeSuggestedAlpha, 0.45);
    MacLayout.debugActive = true;
    final alpha = PickerMetrics.timeSuggestedAlpha;
    MacLayout.debugActive = null;
    expect(weakest(alpha), greaterThanOrEqualTo(4.5));
    expect(weakest(alpha - 0.01), lessThan(4.5));
  });

  for (final dark in [false, true]) {
    testWidgets('the old value is read at 3 : 1 and the half it would take at '
        '4.5 : 1, ${dark ? 'dark' : 'light'}', (tester) async {
      useMacLayout(tester);
      await open(tester, use24h: false, dark: dark);
      final scheme = dark ? AppTheme.darkScheme : AppTheme.lightScheme;
      double contrast(Color ink, Color ground) => MarkerContrast.contrastRatio(
        Color.alphaBlend(ink, ground).computeLuminance(),
        ground.computeLuminance(),
      );
      final old = drawn(tester, SemanticsIds.timePadHour, '9').text.style!;
      expect(old.color!.a, closeTo(0.55, 0.01));
      expect(
        contrast(old.color!, scheme.primaryContainer),
        greaterThanOrEqualTo(3),
      );

      await type(tester, '7');
      await tester.pumpAndSettle();
      final half = tester
          .widgetList<Text>(find.text('AM'))
          .map((text) => text.style?.color)
          .nonNulls
          .single;
      expect(contrast(half, scheme.pageGround), greaterThanOrEqualTo(4.5));
      for (final id in [SemanticsIds.timePadDigit(5), SemanticsIds.timePadPm]) {
        expect(material(tester, id).color, scheme.surfaceContainerHighest);
      }
    });
  }

  for (final dark in [false, true]) {
    for (final zoom in const [1.0, 2.0]) {
      testWidgets('meets the guidelines at $zoom, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        useMacLayout(tester);
        await open(
          tester,
          use24h: false,
          dark: dark,
          zoom: zoom,
          caption: TimePadCaptions.endsAfter(
            lookupAppLocalizations(const Locale('en')),
            90,
          ),
        );
        await expectMeetsGuidelines(tester);
      });
    }
  }

  testWidgets('a key under the pointer has the tint and no shadow', (
    tester,
  ) async {
    useMacLayout(tester);
    await open(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(digit(5)));
    await tester.pumpAndSettle();
    expect(material(tester, SemanticsIds.timePadDigit(5)).elevation, 0);
    final overlay = tester
        .widget<InkWell>(
          find.descendant(of: digit(5), matching: find.byType(InkWell)),
        )
        .overlayColor!;
    for (final (state, alpha) in [
      (WidgetState.hovered, 0.08),
      (WidgetState.pressed, 0.1),
    ]) {
      expect(
        overlay.resolve({state}),
        isSameColorAs(AppTheme.lightScheme.onSurface.withValues(alpha: alpha)),
      );
    }
  });

  group('↩', () {
    testWidgets('that opened it does not answer while it is held', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester, byKey: true);
      expect(popover, findsOneWidget);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(popover, findsOneWidget);
      await press(tester, LogicalKeyboardKey.numpadEnter);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, 9 * 60));
    });

    for (final hasAnchor in [true, false]) {
      testWidgets('held as Done does not open it again from its row, '
          '${hasAnchor ? 'beside it' : 'in a panel'}', (tester) async {
        useMacLayout(tester);
        final answer = await open(tester, byKey: true, hasAnchor: hasAnchor);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ]) {
          answer.times = 0;
          await tester.sendKeyDownEvent(key);
          await tester.pump();
          for (var repeat = 0; repeat < 3; repeat++) {
            await tester.sendKeyRepeatEvent(key);
            await tester.pumpAndSettle();
          }
          await tester.sendKeyUpEvent(key);
          await tester.pumpAndSettle();
          expect((answer.times, answer.value), (1, 9 * 60));
          expect(find.byType(TimePadSheet), findsNothing);

          // A press of its own does.
          expect(isOnRow(tester), isTrue);
          await press(tester, key);
          await tester.pumpAndSettle();
          expect(find.byType(TimePadSheet), findsOneWidget);
        }
      });

      testWidgets(
        'with ⌘ is Done ${hasAnchor ? 'beside its row' : 'in a '
                  'panel'}, and nothing while that is off',
        (tester) async {
          useMacLayout(tester);
          final answer = await open(
            tester,
            use24h: false,
            hasAnchor: hasAnchor,
          );
          expect(popover, hasAnchor ? findsOneWidget : findsNothing);
          await type(tester, '0');
          for (final modifier in [null, LogicalKeyboardKey.meta]) {
            await press(tester, LogicalKeyboardKey.enter, with_: modifier);
            await tester.pumpAndSettle();
            expect(answer.times, 0);
          }
          await type(tester, '7');
          await press(
            tester,
            LogicalKeyboardKey.enter,
            with_: LogicalKeyboardKey.meta,
          );
          await tester.pumpAndSettle();
          expect((answer.times, answer.value), (1, 7 * 60));
        },
      );
    }
  });

  testWidgets('Space held on :00 does not open it again from its row', (
    tester,
  ) async {
    useMacLayout(tester);
    final answer = await open(tester);
    await tabTo(tester, SemanticsIds.timePadOnTheHour);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect((answer.times, answer.value), (1, 9 * 60));
    expect(popover, findsNothing);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await press(tester, LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(popover, findsOneWidget);
  });

  group('left', () {
    testWidgets('by a click outside it answers as its Done would', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester, initialMinute: 9 * 60 + 15);
      await type(tester, '18');
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, 18 * 60 + 15));
    });

    testWidgets('by a click outside it takes one digit as its Done would', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester, initialMinute: 9 * 60 + 15);
      await type(tester, '1');
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, 60 + 15));
    });

    testWidgets('by a click outside it answers nothing while it asks for AM or '
        'PM, where Done takes the half it suggests', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester, use24h: false);
      await type(tester, '130');
      await tester.pumpAndSettle();
      expect(find.text('AM or PM?'), findsOneWidget);
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, null));

      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await type(tester, '130');
      await click(tester, SemanticsIds.timePadDone);
      expect(answer.times, 2);
      expect(answer.value, isIn([60 + 30, 13 * 60 + 30]));
    });

    testWidgets('by a click outside it answers nothing where no time was '
        'given', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await click(tester, SemanticsIds.timePadMinute);
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, null));

      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await type(tester, '1');
      await press(tester, LogicalKeyboardKey.backspace);
      await clickOutside(tester);
      expect((answer.times, answer.value), (2, null), reason: 'taken back');
    });

    testWidgets('by a click outside it answers nothing while Done is off', (
      tester,
    ) async {
      useMacLayout(tester);
      final answer = await open(tester, use24h: false);
      await type(tester, '0');
      await clickOutside(tester);
      expect((answer.times, answer.value), (1, null));
    });

    testWidgets('by Esc or its ✕ it answers nothing', (tester) async {
      useMacLayout(tester);
      final answer = await open(tester);
      await type(tester, '18');
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, null));

      await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await type(tester, '18');
      await click(tester, SemanticsIds.timePadCancel);
      expect((answer.times, answer.value), (2, null));
    });

    testWidgets('by a tap outside on the phone it answers nothing', (
      tester,
    ) async {
      final answer = await open(tester);
      await type(tester, '18');
      await tester.tapAt(const Offset(20, 60));
      await tester.pumpAndSettle();
      expect((answer.times, answer.value), (1, null));
    });
  });

  testWidgets('it is named by its title', (tester) async {
    useMacLayout(tester);
    await open(tester);
    final name = tester.getSemantics(find.byType(FormPopoverName));
    expect(name.label, 'Start time');
    expect(name.flagsCollection.namesRoute, isTrue);
  });
}

class _Answer {
  int? value;

  /// How often the pad was closed.
  int times = 0;
}
