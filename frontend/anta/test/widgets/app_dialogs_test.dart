import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/data_notice.dart';
import 'package:anta/widgets/app_dialogs.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// `AppDialogs.textInput`, the one text prompt: what its callers have always
/// had — a cancel that returns null, Enter and Save returning the text — and
/// what the saved lists' name dialog brought into it (D33 of
/// `docs/calendar-overview-list-roadmap.md`): the suggestion selected whole,
/// a soft warning line per keystroke on the counter's line, Save held while
/// the text is empty, and
/// the ids a device flow taps.
void main() {
  late List<String?> answers;

  Future<void> open(
    WidgetTester tester, {
    String initialValue = 'Suggested name',
    bool selectAll = false,
    bool allowEmpty = true,
    String? Function(String text)? warningFor,
    String? fieldIdentifier,
    String? confirmIdentifier,
    int? maxLength,
  }) async {
    answers = [];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => answers.add(
                  await AppDialogs.textInput(
                    context,
                    title: 'Name it',
                    labelText: 'Name',
                    initialValue: initialValue,
                    maxLength: maxLength,
                    selectAll: selectAll,
                    allowEmpty: allowEmpty,
                    warningFor: warningFor,
                    fieldIdentifier: fieldIdentifier,
                    confirmIdentifier: confirmIdentifier,
                  ),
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

  Finder field() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  TextEditingController controllerOf(WidgetTester tester) =>
      tester.widget<TextField>(field()).controller!;

  FilledButton save(WidgetTester tester) => tester.widget<FilledButton>(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    ),
  );

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  /// [text]'s style as drawn: the ambient default under the widget's own.
  TextStyle resolvedStyle(WidgetTester tester, String text) {
    final finder = inDialog(text);
    return DefaultTextStyle.of(
      tester.element(finder),
    ).style.merge(tester.widget<Text>(finder).style);
  }

  /// The dialog's card, not the route-filling box `AlertDialog` reports.
  double dialogHeight(WidgetTester tester) => tester
      .getSize(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Material),
            )
            .first,
      )
      .height;

  testWidgets('by default the caret ends the text, Save returns it, and '
      'cancel returns null', (tester) async {
    await open(tester);
    expect(
      controllerOf(tester).selection,
      const TextSelection.collapsed(offset: 'Suggested name'.length),
    );
    expect(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm), findsOne);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(answers, ['Suggested name']);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answers, ['Suggested name', null]);
  });

  testWidgets('selectAll opens with the whole suggestion selected, so typing '
      'replaces it', (tester) async {
    await open(tester, selectAll: true);
    expect(
      controllerOf(tester).selection,
      const TextSelection(baseOffset: 0, extentOffset: 'Suggested name'.length),
    );
  });

  testWidgets('without allowEmpty Save and Enter do nothing while the trimmed '
      'text is empty', (tester) async {
    await open(tester, allowEmpty: false);
    expect(save(tester).onPressed, isNotNull);

    await tester.enterText(field(), '   ');
    await tester.pump();
    expect(save(tester).onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(answers, isEmpty);

    await tester.enterText(field(), 'Kept');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(answers, ['Kept']);
  });

  testWidgets('warningFor is asked per keystroke and its line, in the error '
      'colour at the counter\'s metrics, never blocks Save', (tester) async {
    const taken = '"Taken" already exists';
    final asked = <String>[];
    await open(
      tester,
      maxLength: 60,
      warningFor: (text) {
        asked.add(text);
        return text == 'Taken' ? taken : null;
      },
    );
    expect(inDialog(taken), findsNothing);

    await tester.enterText(field(), 'Taken');
    await tester.pump();
    expect(asked.last, 'Taken');
    expect(inDialog(taken), findsOneWidget);
    final line = resolvedStyle(tester, taken);
    final counter = resolvedStyle(tester, '5/60');
    expect(line.color, Theme.of(tester.element(field())).colorScheme.error);
    expect(line.fontSize, counter.fontSize);
    expect(line.height, counter.height);
    expect(save(tester).onPressed, isNotNull);

    await tester.enterText(field(), 'Free');
    await tester.pump();
    expect(asked.last, 'Free');
    expect(inDialog(taken), findsNothing);

    await tester.enterText(field(), 'Taken');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(answers, ['Taken']);
  });

  testWidgets('the counter is onSurfaceVariant, never the warning\'s red, '
      'with no warning up', (tester) async {
    for (final warningFor in <String? Function(String)?>[
      null,
      (text) => text == 'Taken' ? 'Already exists' : null,
    ]) {
      await open(tester, maxLength: 60, warningFor: warningFor);
      await tester.enterText(field(), 'Free');
      await tester.pump();
      expect(
        resolvedStyle(tester, '4/60').color,
        Theme.of(tester.element(field())).colorScheme.onSurfaceVariant,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('beside a counter the warning takes the counter\'s line: the '
      'dialog does not grow', (tester) async {
    await open(
      tester,
      maxLength: 60,
      warningFor: (text) => text == 'Taken' ? 'Already exists' : null,
    );
    await tester.enterText(field(), 'Taker');
    await tester.pump();
    final before = dialogHeight(tester);
    final fieldBefore = tester.getSize(field()).height;

    await tester.enterText(field(), 'Taken');
    await tester.pump();

    expect(inDialog('Already exists'), findsOneWidget);
    expect(tester.getSize(field()).height, fieldBefore);
    expect(dialogHeight(tester), before);
  });

  testWidgets('the identifiers land on the field and on Save, replacing the '
      'generic confirm id', (tester) async {
    await open(
      tester,
      fieldIdentifier: SemanticsIds.filterPresetName,
      confirmIdentifier: SemanticsIds.filterPresetNameSave,
    );

    expect(
      find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.filterPresetName),
        matching: find.byType(TextField),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.filterPresetNameSave),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm), findsNothing);

    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.filterPresetNameSave),
    );
    await tester.pumpAndSettle();
    expect(answers, ['Suggested name']);
  });

  // Measured with Roboto: the test font's square glyphs are about twice as
  // wide and break words no device breaks.
  group('a confirm at 2.0 in German', () {
    setUpAll(loadGoldenFonts);

    testWidgets('a confirm taller than the screen scrolls at 2.0 in German: '
        'nothing overflows, the whole body is reachable, its title and labels '
        'break no word, and confirm still answers (review D2-1, D3-3)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final de = lookupAppLocalizations(const Locale('de'));
      final body = [
        de.syncMergeConfirmBody,
        de.syncStopConfirmBody,
        de.syncMergeConfirmBody,
      ].join(' ');
      final confirmed = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => confirmed.add(
                    await AppDialogs.confirm(
                      context,
                      title: de.syncMergeConfirmTitle('Telefon'),
                      content: body,
                      confirmText: de.syncMergeConfirmAction,
                      icon: Icons.merge_rounded,
                    ),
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
      expect(tester.takeException(), isNull);

      final scrollable = find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(
        tester.getRect(find.text(body)).bottom,
        lessThanOrEqualTo(tester.getRect(scrollable).bottom + 0.5),
      );

      // Medium weight keeps the clamped title above the body (D4-2).
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.text(de.syncMergeConfirmTitle('Telefon')),
            )
            .text
            .style
            ?.fontWeight,
        FontWeight.w500,
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(body))
            .text
            .style
            ?.fontWeight,
        isNot(FontWeight.w500),
      );

      // The title and the labels clamp their scale: whole, and no word wider
      // than the line it sits on (a narrower line breaks it mid-word).
      for (final text in [
        de.syncMergeConfirmTitle('Telefon'),
        de.syncMergeConfirmAction,
        de.cancel,
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
        expect(
          paragraph.size.width + 0.5,
          greaterThanOrEqualTo(paragraph.getMinIntrinsicWidth(double.infinity)),
          reason: text,
        );
      }
      final confirm = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.sheetConfirm),
      );
      final label = tester.getRect(find.text(de.syncMergeConfirmAction));
      expect(confirm.left, lessThanOrEqualTo(label.left));
      expect(confirm.right, greaterThanOrEqualTo(label.right));

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
      await tester.pumpAndSettle();
      expect(confirmed, [true]);
    });

    testWidgets('an action dialog — the sync restart prompt — clamps its '
        'title and its button the same way: medium weight, no word broken, '
        'the label inside its button (review RC3c-2)', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final de = lookupAppLocalizations(const Locale('de'));
      var acted = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => AppDialogs.action(
                    context,
                    title: de.restartRequiredTitle,
                    content: de.restartRequiredNewDatabase,
                    actionText: de.exitApp,
                    icon: Icons.restart_alt_rounded,
                    onAction: () => acted++,
                    actionIdentifier: SemanticsIds.sharingSyncRestart,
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
      expect(tester.takeException(), isNull);

      final title = tester.renderObject<RenderParagraph>(
        find.text(de.restartRequiredTitle),
      );
      expect(title.text.style?.fontWeight, FontWeight.w500);
      for (final paragraph in [
        title,
        tester.renderObject<RenderParagraph>(find.text(de.exitApp)),
      ]) {
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
          paragraph.size.width + 0.5,
          greaterThanOrEqualTo(paragraph.getMinIntrinsicWidth(double.infinity)),
        );
      }
      final button = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.sharingSyncRestart),
      );
      final label = tester.getRect(find.text(de.exitApp));
      expect(button.left, lessThanOrEqualTo(label.left));
      expect(button.right, greaterThanOrEqualTo(label.right));

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.sharingSyncRestart),
      );
      expect(acted, 1);
    });

    testWidgets('an action dialog taller than the screen — the data notice '
        '— scrolls at 2.0 in German: nothing overflows, the whole message is '
        'reachable and its button stays on screen; made a notice, it also '
        'closes on a tap outside (cloud-multi-user-roadmap §9 R2)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final de = lookupAppLocalizations(const Locale('de'));
      final body = dataNoticeParagraphs(de).join('\n\n');
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => AppDialogs.action(
                    context,
                    title: de.dataNoticeTitle,
                    content: body,
                    actionText: de.close,
                    barrierDismissible: true,
                    actionIdentifier: SemanticsIds.sharingDataNoticeClose,
                    onAction: () => Navigator.of(context).pop(),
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
      expect(tester.takeException(), isNull);

      final scrollable = find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text(body)).bottom,
        lessThanOrEqualTo(tester.getRect(scrollable).bottom + 0.5),
      );
      final button = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.sharingDataNoticeClose),
      );
      expect(button.top, greaterThanOrEqualTo(0));
      expect(button.bottom, lessThanOrEqualTo(780));

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('an action dialog that must be answered stays up on a tap '
        'outside', (tester) async {
      final de = lookupAppLocalizations(const Locale('de'));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('de'),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => AppDialogs.action(
                    context,
                    title: de.restartRequiredTitle,
                    content: de.restartRequiredNewDatabase,
                    actionText: de.exitApp,
                    onAction: () {},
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

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  testWidgets('progress: the step\'s line and bar follow the work, Cancel is '
      'disabled rather than hidden, the height never moves, and neither the '
      'barrier nor back closes it', (tester) async {
    final semantics = tester.ensureSemantics();
    // A phone's width, and a second step that wraps where the first does
    // not: a dialog sized by the shown line alone would grow at the switch.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const short = 'Copying';
    const long =
        'Checking the whole file, page by page, before it may become one of '
        'your databases';
    final state = ValueNotifier<ProgressDialogState>((
      step: 0,
      fraction: 0.4,
      canCancel: true,
    ));
    addTearDown(state.dispose);
    var cancels = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => AppDialogs.progress(
                  context,
                  steps: const [short, long],
                  listenable: state,
                  read: () => state.value,
                  onCancel: () => cancels++,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    LinearProgressIndicator bar() =>
        tester.widget(find.byType(LinearProgressIndicator));
    TextButton cancel() => tester.widget(
      find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.sheetCancel),
        matching: find.byType(TextButton),
      ),
    );
    final surface = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Material),
        )
        .first;

    // The hidden step counts as offstage to a finder, though it is laid out.
    expect(
      tester.getSize(find.text(long, skipOffstage: false)).height,
      greaterThan(tester.getSize(find.text(short)).height),
      reason: 'the second step wraps, so the pin below can fail',
    );
    expect(bar().value, 0.4);
    expect(find.bySemanticsLabel(short), findsOneWidget);
    expect(find.bySemanticsLabel(long), findsNothing);
    final copyingSize = tester.getSize(surface);
    await tester.tap(find.text('Cancel'));
    expect(cancels, 1);

    state.value = (step: 1, fraction: null, canCancel: false);
    await tester.pump();

    expect(bar().value, isNull);
    expect(cancel().onPressed, isNull);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.bySemanticsLabel(long), findsOneWidget);
    expect(find.bySemanticsLabel(short), findsNothing);
    expect(tester.getSize(surface), copyingSize);

    await tester.tapAt(const Offset(4, 4));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);

    semantics.dispose();
  });

  group('on the Mac', () {
    final long = List.filled(20, 'a longer message').join(' ');
    const enters = [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter];

    late List<Object?> given;

    /// Opens what [ask] shows from a page of its own, over a home page, so an
    /// answer popped twice would take that page down too.
    Future<void> ask(
      WidgetTester tester,
      Future<Object?> Function(BuildContext context) ask, {
      PointerDeviceKind kind = PointerDeviceKind.touch,
    }) async {
      given = [];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          initialRoute: '/page',
          routes: {
            '/': (_) => const Scaffold(body: Text('home')),
            '/page': (_) => Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async => given.add(await ask(context)),
                  child: const Text('ask'),
                ),
              ),
            ),
          },
        ),
      );
      await tester.tap(find.text('ask'), kind: kind);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    }

    Future<bool> confirm(BuildContext context, {bool isDestructive = false}) =>
        AppDialogs.confirm(
          context,
          title: 'Sure?',
          content: 'Body',
          confirmText: 'Do it',
          isDestructive: isDestructive,
        );

    Future<int?> choose(BuildContext context, {int? currentValue}) =>
        AppDialogs.choose<int>(
          context,
          title: 'Pick',
          options: const [
            (value: 1, label: 'One', icon: null),
            (value: 2, label: 'Two', icon: null),
          ],
          currentValue: currentValue,
        );

    double cardWidth(WidgetTester tester) => tester
        .getSize(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Material),
              )
              .first,
        )
        .width;

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    final wide = <String, Future<Object?> Function(BuildContext)>{
      'a message': (context) =>
          AppDialogs.confirm(context, title: 'Sure?', content: long),
      'a notice': (context) => AppDialogs.action(
        context,
        title: 'Done',
        content: long,
        actionText: 'Close',
        onAction: () {},
      ),
      'a chooser': choose,
      'a radio chooser': (context) => AppDialogs.radioSelect<int>(
        context,
        title: 'Pick',
        options: const [(value: 1, label: 'One', subtitle: null)],
        currentValue: 1,
      ),
      'a prompt': (context) =>
          AppDialogs.textInput(context, title: 'A title longer than the line'),
      'the counter form': AppDialogs.counterForm,
    };
    for (final MapEntry(key: name, value: show) in wide.entries) {
      testWidgets('$name is at most 400 wide', (tester) async {
        useMacLayout(tester);
        await ask(tester, show);

        expect(cardWidth(tester), lessThanOrEqualTo(400));
        if (name != 'the counter form') expect(cardWidth(tester), 400);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a wide window without the Mac layout keeps its width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await ask(tester, choose);

      expect(cardWidth(tester), 1280 - 2 * 40);
    });

    for (final key in enters) {
      testWidgets('${key.debugName} cancels a confirm, whatever its colour', (
        tester,
      ) async {
        useMacLayout(tester);
        for (final question in [
          confirm,
          (BuildContext context) => confirm(context, isDestructive: true),
          AppDialogs.confirmDiscard,
        ]) {
          await ask(tester, question);
          await press(tester, key);
          expect(given, [false]);
          expect(find.byType(AlertDialog), findsNothing);
        }
      });
    }

    testWidgets('a second Enter while the dialog closes leaves the page', (
      tester,
    ) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.enter);

      expect(given, [false]);
      expect(find.text('ask'), findsOneWidget);
    });

    testWidgets('Enter with a modifier does not answer', (tester) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(given, isEmpty);
    });

    testWidgets('the Enter that opened a confirm does not answer it while it '
        'is held', (tester) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await press(tester, LogicalKeyboardKey.escape);
      expect(given, [false]);
      given = [];
      Focus.of(tester.element(find.text('ask'))).requestFocus();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      }
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(given, isEmpty);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(given, isEmpty);
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, [false]);
    });

    BorderSide? outlineOf(WidgetTester tester, String label) =>
        (tester
                    .widget<Material>(
                      find
                          .ancestor(
                            of: find.text(label),
                            matching: find.byType(Material),
                          )
                          .first,
                    )
                    .shape
                as OutlinedBorder?)
            ?.side;

    testWidgets('a destructive confirm opens with the focus on Cancel, whose '
        'line marks what Enter presses', (tester) async {
      useMacLayout(tester);
      // By the mouse: a finger's tap turns the highlights off.
      await ask(
        tester,
        (context) => confirm(context, isDestructive: true),
        kind: PointerDeviceKind.mouse,
      );

      expect(
        Focus.of(tester.element(find.text('Cancel'))).hasPrimaryFocus,
        isTrue,
      );
      final line = BorderSide(
        color: AppTheme.light().colorScheme.primary,
        width: ShellMetrics.focusRingWidth,
      );
      expect(outlineOf(tester, 'Cancel'), line);

      await press(tester, LogicalKeyboardKey.tab);
      expect(outlineOf(tester, 'Cancel'), isNot(line));
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, [true]);
    });

    testWidgets('a confirm that is not destructive, and one on the phone, '
        'leave Cancel without the focus', (tester) async {
      bool cancelHasFocus() =>
          Focus.of(tester.element(find.text('Cancel'))).hasFocus;
      await ask(tester, (context) => confirm(context, isDestructive: true));
      expect(cancelHasFocus(), isFalse);

      useMacLayout(tester);
      await ask(tester, confirm);
      expect(cancelHasFocus(), isFalse);
    });

    for (final key in [...enters, LogicalKeyboardKey.space]) {
      testWidgets('the ${key.debugName} that opened a destructive confirm does '
          'not press Cancel while it is held', (tester) async {
        useMacLayout(tester);
        await ask(tester, (context) => confirm(context, isDestructive: true));
        await press(tester, LogicalKeyboardKey.escape);
        given = [];
        Focus.of(tester.element(find.text('ask'))).requestFocus();
        await tester.pump();

        await tester.sendKeyDownEvent(key);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          await tester.sendKeyRepeatEvent(key);
        }
        await tester.sendKeyUpEvent(key);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(given, isEmpty);

        await press(tester, key);
        expect(given, [false]);
      });
    }

    testWidgets('Enter presses the button Tab has reached', (tester) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);

      expect(given, [true]);
    });

    testWidgets('a click on the barrier cancels', (tester) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await tester.tapAt(const Offset(20, 20), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();

      expect(given, [false]);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Esc cancels', (tester) async {
      useMacLayout(tester);
      await ask(tester, confirm);
      await press(tester, LogicalKeyboardKey.escape);
      expect(given, [false]);

      await ask(tester, (context) => choose(context, currentValue: 2));
      await press(tester, LogicalKeyboardKey.escape);
      expect(given, [null]);
    });

    testWidgets('Enter keeps the value a chooser opened on, and does nothing '
        'in a bare list', (tester) async {
      useMacLayout(tester);
      await ask(tester, (context) => choose(context, currentValue: 2));
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, [2]);

      await ask(
        tester,
        (context) => AppDialogs.radioSelect<int>(
          context,
          title: 'Pick',
          options: const [
            (value: 1, label: 'One', subtitle: null),
            (value: 2, label: 'Two', subtitle: null),
          ],
          currentValue: 1,
        ),
      );
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, [1]);

      await ask(tester, choose);
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('Enter does not press a notice\'s one button', (tester) async {
      useMacLayout(tester);
      var presses = 0;
      await ask(
        tester,
        (context) => AppDialogs.action(
          context,
          title: 'Done',
          content: 'Body',
          actionText: 'Close',
          onAction: () => presses++,
        ),
      );
      for (final key in enters) {
        await press(tester, key);
      }

      expect(presses, 0);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('Enter does nothing to work in progress', (tester) async {
      useMacLayout(tester);
      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              page = context;
              return const Scaffold(body: Text('page'));
            },
          ),
        ),
      );

      final work = Completer<int>();
      int? result;
      unawaited(
        AppDialogs.runWithLoading<int>(
          page,
          message: 'Working',
          work: () => work.future,
        ).then((value) => result = value),
      );
      await tester.pump(const Duration(milliseconds: 300));
      for (final key in enters) {
        await tester.sendKeyEvent(key);
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Working'), findsOneWidget);
      expect(result, isNull);
      work.complete(7);
      await tester.pumpAndSettle();
      expect(result, 7);
      expect(find.text('page'), findsOneWidget);

      var cancels = 0;
      final step = ValueNotifier<int>(0);
      addTearDown(step.dispose);
      unawaited(
        AppDialogs.progress(
          page,
          steps: const ['Copying'],
          listenable: step,
          read: () => (step: 0, fraction: 0.5, canCancel: true),
          onCancel: () => cancels++,
        ),
      );
      await tester.pumpAndSettle();
      for (final key in enters) {
        await press(tester, key);
      }
      expect(cancels, 0);
      expect(find.text('Copying'), findsOneWidget);
    });

    testWidgets('Enter does not save a prompt that needs a text and has none, '
        'its field focused or not', (tester) async {
      useMacLayout(tester);
      await ask(
        tester,
        (context) =>
            AppDialogs.textInput(context, title: 'Name it', allowEmpty: false),
      );
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, isEmpty);

      await tester.tapAt(
        tester.getCenter(inDialog('Name it')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse,
      );
      for (final key in enters) {
        await press(tester, key);
      }
      expect(given, isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Mine');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, ['Mine']);
    });

    testWidgets('a prompt\'s field keeps its own Enter, and Enter saves once '
        'the field has lost the focus', (tester) async {
      useMacLayout(tester);
      Future<String?> name(BuildContext context) =>
          AppDialogs.textInput(context, title: 'Name it', initialValue: 'Mine');
      await ask(tester, name);
      final focus = tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode;
      expect(focus.hasPrimaryFocus, isTrue);
      // The key itself is the field's, as it was: the text input's action is
      // what submits.
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(given, ['Mine']);

      await ask(tester, name);
      await tester.tapAt(
        tester.getCenter(inDialog('Name it')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.enter);
      expect(given, ['Mine']);
    });

    testWidgets('without the Mac layout Enter answers nothing', (tester) async {
      await ask(tester, confirm);
      await press(tester, LogicalKeyboardKey.enter);

      expect(given, isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('a loading dialog', () {
    Future<BuildContext> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: Text('page')),
        ),
      );
      return tester.element(find.text('page'));
    }

    testWidgets('on the phone is there with the next frame, and goes with the '
        'work', (tester) async {
      final page = await pump(tester);
      AppDialogs.showLoading(page, message: 'Working');
      await tester.pump();
      expect(find.text('Working'), findsOneWidget);
      Navigator.pop(page);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      final work = Completer<int>();
      final result = AppDialogs.runWithLoading<int>(
        page,
        message: 'Working',
        work: () => work.future,
      );
      await tester.pump();
      expect(find.text('Working'), findsOneWidget);
      work.complete(7);
      expect(await result, 7);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('page'), findsOneWidget);
    });

    testWidgets('on the Mac waits, and work that is quicker shows none and '
        'pops no page', (tester) async {
      useMacLayout(tester);
      final root = await pump(tester);
      unawaited(
        Navigator.of(root).push(
          MaterialPageRoute<void>(builder: (_) => const Text('over it')),
        ),
      );
      await tester.pumpAndSettle();
      final page = tester.element(find.text('over it'));

      final slow = Completer<int>();
      var result = AppDialogs.runWithLoading<int>(
        page,
        message: 'Working',
        work: () => slow.future,
      );
      await tester.pump(ShellMetrics.busyDelay);
      expect(find.text('Working'), findsOneWidget);
      slow.complete(1);
      expect(await result, 1);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('over it'), findsOneWidget);

      final quicker = Completer<int>();
      result = AppDialogs.runWithLoading<int>(
        page,
        message: 'Working',
        work: () => quicker.future,
      );
      await tester.pump(
        ShellMetrics.busyDelay - const Duration(milliseconds: 1),
      );
      expect(find.byType(AlertDialog), findsNothing);
      quicker.complete(2);
      expect(await result, 2);
      await tester.pump(ShellMetrics.busyDelay);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('over it'), findsOneWidget);

      await expectLater(
        AppDialogs.runWithLoading<int>(
          page,
          message: 'Working',
          work: () async => throw StateError('no'),
        ),
        throwsStateError,
      );
      await tester.pumpAndSettle();
      expect(find.text('over it'), findsOneWidget);
    });

    testWidgets('closed twice takes one dialog, and one whose page is gone '
        'never comes', (tester) async {
      useMacLayout(tester);
      final page = await pump(tester);
      final loading = AppDialogs.openLoading(page, message: 'Working');
      await tester.pump(ShellMetrics.busyDelay);
      expect(find.text('Working'), findsOneWidget);
      loading
        ..close()
        ..close();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('page'), findsOneWidget);

      AppDialogs.openLoading(page, message: 'Working');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(ShellMetrics.busyDelay);
      expect(tester.takeException(), isNull);
    });
  });
}
