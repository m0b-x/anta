import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/widgets/markdown_bar.dart';

/// The shortcut editor's "before" / "after" fields continue a list on
/// Enter, exactly as the note editor does. They used to do it with a
/// second, private list grammar that knew `-` and `N.` and nothing else,
/// dropped indentation, and parsed an unbounded digit run with
/// `int.parse` — so a 20-digit ordinal plus Enter threw a
/// `FormatException` out of a text-field listener.
///
/// These cases are the shapes the shared [MarkdownListUtils] grammar
/// answers and the private pair did not.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MarkdownBarBloc barBloc;
  late CounterBloc counterBloc;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_shortcut_editor');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    barBloc = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    )..add(const LoadMarkdownBar());
    counterBloc = CounterBloc(
      counterService: await CounterService.getInstance(),
    );
  });

  tearDown(() async {
    await barBloc.close();
    await counterBloc.close();
  });

  /// Mounts the page and returns the "before text" field's controller —
  /// the one `_handleTextChange` watches.
  Future<TextEditingController> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<MarkdownBarBloc>.value(value: barBloc),
          BlocProvider<CounterBloc>.value(value: counterBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: ShortcutEditorPage(onSave: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byType(TextField).at(1);
    expect(field, findsOneWidget);
    return tester.widget<TextField>(field).controller!;
  }

  for (final (name, index) in [('Before', 1), ('After', 2)]) {
    testWidgets('a tap on the bar writes into $name and keeps the focus', (
      tester,
    ) async {
      await pumpPage(tester);
      final field = find.byType(TextField).at(index);
      final TextField(:controller!, :focusNode!) = tester.widget(field);
      await tester.ensureVisible(field);
      await tester.showKeyboard(field);
      await tester.enterText(field, 'one two');
      controller.selection = const TextSelection(
        baseOffset: 4,
        extentOffset: 7,
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(MarkdownBar),
          matching: find.bySemanticsIdentifier(
            SemanticsIds.markdownBarShortcut('default_bold'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.text, 'one **two**');
      expect(controller.selection, const TextSelection.collapsed(offset: 11));
      expect(focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  }

  /// Rewrites the field the way typing would: the text grows and the
  /// caret sits at its end, which is the shape `_handleTextChange` reads.
  void type(TextEditingController controller, String text) {
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  // The page has no field for a shortcut's category — the list's ⋮ sets it
  // — and `_save` used to rebuild the shortcut without it, so every edit
  // dropped a shortcut out of its group (`docs/guide-hub-roadmap.md` D37).
  testWidgets('saving an edited shortcut hands back the category the list '
      'gave it', (tester) async {
    CustomMarkdownShortcut? saved;
    final shortcut = CustomMarkdownShortcut(
      id: 'own-set',
      label: 'Set',
      iconCodePoint: Icons.tag.codePoint,
      iconFontFamily: 'MaterialIcons',
      beforeText: '- [ ] ',
      afterText: '',
      isVisible: false,
      category: 'Gym',
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<MarkdownBarBloc>.value(value: barBloc),
          BlocProvider<CounterBloc>.value(value: counterBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          // Under a route of its own: saving pops the page.
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ShortcutEditorPage(
                    shortcut: shortcut,
                    onSave: (value) => saved = value,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.category, 'Gym');
    expect(saved, shortcut);
    expect(find.byType(ShortcutEditorPage), findsNothing);
  });

  // The bar here works, unlike the settings page's preview, and a series has
  // no place in a shortcut's own text.
  testWidgets('the bar leaves the Generator out, shown on the note\'s bar or '
      'not', (tester) async {
    final shipped = barBloc.state as MarkdownBarLoaded;
    final profileId = shipped.activeProfile.id;
    Future<void> store(List<CustomMarkdownShortcut> shortcuts) async {
      barBloc.add(UpdateShortcuts(profileId: profileId, shortcuts: shortcuts));
      await barBloc.stream.first;
    }

    await tester.runAsync(
      () => store([
        for (final s in shipped.currentShortcuts)
          if (s.id == 'default_generator') s.copyWith(isVisible: true) else s,
      ]),
    );
    await pumpPage(tester);
    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();

    final bar = tester.widget<MarkdownBar>(find.byType(MarkdownBar));
    expect(bar.shortcuts.map((s) => s.id), contains('default_generator'));
    expect(bar.onGenerator, isNull);
    expect(find.byIcon(Icons.today), findsOneWidget);
    expect(find.byIcon(Icons.bolt), findsNothing);

    await tester.runAsync(() => store(shipped.currentShortcuts));
  });

  testWidgets('Enter continues a `*` bullet the old grammar ignored', (
    tester,
  ) async {
    final controller = await pumpPage(tester);

    type(controller, '* squat');
    type(controller, '* squat\n');
    await tester.pump();

    expect(controller.text, '* squat\n* ');
  });

  testWidgets('Enter keeps a nested item at its own depth', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '  - squat');
    type(controller, '  - squat\n');
    await tester.pump();

    expect(controller.text, '  - squat\n  - ');
  });

  testWidgets('Enter continues an `N)` ordered item', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '3) third');
    type(controller, '3) third\n');
    await tester.pump();

    expect(controller.text, '3) third\n4) ');
  });

  testWidgets('Enter after an ordinal too large for an int does not throw', (
    tester,
  ) async {
    final controller = await pumpPage(tester);

    // `int.parse` on this threw a `FormatException` straight out of the
    // controller listener; the shared grammar's `int.tryParse` falls back.
    type(controller, '99999999999999999999. x');
    type(controller, '99999999999999999999. x\n');
    await tester.pump();

    expect(controller.text, startsWith('99999999999999999999. x\n'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Enter on an empty item drops the item line', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '- squat\n- ');
    type(controller, '- squat\n- \n');
    await tester.pump();

    expect(controller.text, '- squat\n');
  });

  testWidgets('Enter continues a quote', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '> squat');
    type(controller, '> squat\n');
    await tester.pump();

    expect(controller.text, '> squat\n> ');
  });

  testWidgets('Enter continues a list inside a quote', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '> - squat');
    type(controller, '> - squat\n');
    await tester.pump();

    expect(controller.text, '> - squat\n> - ');
  });

  testWidgets('Enter on an empty quote line ends the quote', (tester) async {
    final controller = await pumpPage(tester);

    type(controller, '> squat\n> ');
    type(controller, '> squat\n> \n');
    await tester.pump();

    expect(controller.text, '> squat\n');
    expect(controller.selection, const TextSelection.collapsed(offset: 8));
  });

  testWidgets('Enter on an empty nested item outdents it one level', (
    tester,
  ) async {
    final controller = await pumpPage(tester);

    type(controller, '- squat\n  - ');
    type(controller, '- squat\n  - \n');
    await tester.pump();

    expect(controller.text, '- squat\n- ');
    expect(controller.selection, const TextSelection.collapsed(offset: 10));
  });

  testWidgets('Enter that splits content off a bare marker continues it', (
    tester,
  ) async {
    final controller = await pumpPage(tester);

    type(controller, '- squat');
    controller.value = const TextEditingValue(
      text: '- \nsquat',
      selection: TextSelection.collapsed(offset: 3),
    );
    await tester.pump();

    expect(controller.text, '- \n- squat');
    expect(controller.selection, const TextSelection.collapsed(offset: 5));
  });
}
