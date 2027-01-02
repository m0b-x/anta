import 'dart:async';
import 'dart:io';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/pages/markdown_settings_page.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../goldens/support/golden_fonts.dart';
import 'shell_harness.dart';

/// The Editor's pages in the Mac's Settings, over the services they read. The
/// bar's service has no seam for a fake, so the app's own database is opened
/// once for a suite, in real time.
class EditorSettingsHarness {
  late Directory _files;
  late MarkdownBarBloc bars;
  late CounterBloc counters;
  late AppSettingsBloc appSettings;
  late ShellHarness shell;

  /// What the page of one shortcut handed back, in order.
  final List<CustomMarkdownShortcut> saved = [];

  /// A shortcut of the user's own, with every field the page shows filled.
  static const CustomMarkdownShortcut mine = CustomMarkdownShortcut(
    id: 'mine',
    label: 'Sets',
    iconCodePoint: 0xe640,
    iconFontFamily: 'MaterialIcons',
    beforeText: '- ',
    afterText: ' reps',
    insertType: 'wrap',
    category: 'Gym',
  );

  /// The two counters the database holds, whose names outgrow a field.
  late List<String> counterIds;

  /// One with every option in use, a date moved and repeated with two counters.
  CustomMarkdownShortcut get full => CustomMarkdownShortcut(
    id: 'full',
    label: 'Week',
    iconCodePoint: 0xe640,
    iconFontFamily: 'MaterialIcons',
    beforeText: '- {c1} ',
    afterText: '{c2}',
    insertType: 'date',
    dateFormat: 'yyyy-MM-dd',
    dateOffset: const DateOffset(days: 1),
    repeatConfig: const RepeatConfig(count: 3, incrementDate: true),
    counters: [for (final id in counterIds) CounterBinding(counterId: id)],
  );

  /// Registers what every test of a suite needs; to be called in its `main`.
  void register() {
    TestWidgetsFlutterBinding.ensureInitialized();

    setUpAll(() async {
      await loadGoldenFonts();
      await loadMacFontStandIn();
      _files = await Directory.systemTemp.createTemp('anta_editor_settings');
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => _files.path,
          );
      final db = await AppDatabase.getInstance();
      await db.customSelect('SELECT 1').get();
      await SettingsService.getInstance();
    });

    tearDownAll(() async {
      await (await AppDatabase.getInstance()).close();
      try {
        await _files.delete(recursive: true);
      } catch (_) {}
    });

    setUp(() async {
      SettingsPanelRoute.forgetLastLeft();
      saved.clear();
      shell = ShellHarness();
      appSettings = AppSettingsBloc();
      bars = MarkdownBarBloc(barService: await MarkdownBarService.getInstance())
        ..add(const LoadMarkdownBar());
      await bars.stream.firstWhere((state) => state is MarkdownBarLoaded);
      final stored = await CounterService.getInstance();
      for (var i = stored.counters.length; i < 2; i++) {
        await stored.addCounter(
          name: 'Sets of every exercise of the week, all rests counted $i',
        );
      }
      counterIds = [for (final counter in stored.counters) counter.id];
      counters = CounterBloc(counterService: stored)..add(const LoadCounters());
      await counters.stream.firstWhere((state) => state is CounterLoaded);
    });

    tearDown(() async {
      await appSettings.close();
      await bars.close();
      await counters.close();
    });
  }

  /// What [home] is mounted under, for a suite that mounts it itself.
  Widget provide(Widget home) => MultiBlocProvider(
    providers: [
      BlocProvider<MarkdownBarBloc>.value(value: bars),
      BlocProvider<CounterBloc>.value(value: counters),
      BlocProvider<AppSettingsBloc>.value(value: appSettings),
    ],
    child: home,
  );

  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) => shell.pump(
    tester,
    surface: surface,
    locale: locale,
    builder: (context, child) => provide(
      MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  );

  /// Opens Settings at the Editor's page.
  Future<SettingsPanelRoute> openEditor(WidgetTester tester) async {
    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: const MarkdownSettingsPage(allShortcuts: []),
      ),
    );
    await settle(tester);
    return shell.routes.pushed.whereType<SettingsPanelRoute>().last;
  }

  /// [openEditor] with the page of one shortcut over it: [shortcut]'s, or a
  /// new one's.
  Future<SettingsPanelRoute> openShortcut(
    WidgetTester tester, {
    CustomMarkdownShortcut? shortcut = mine,
  }) async {
    final route = await openEditor(tester);
    unawaited(
      AppNavigator.toShortcutEditor(
        tester.element(find.byType(MarkdownSettingsPage)),
        shortcut: shortcut,
        onSave: saved.add,
      ),
    );
    await settle(tester);
    expect(find.byType(ShortcutEditorPage), findsOneWidget);
    return route;
  }

  /// Gives the keys to the control [of] is or holds, with a key pressed last:
  /// after a touch no focus is shown.
  Future<void> focus(WidgetTester tester, Finder of) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    nodeIn(of).requestFocus();
    await settle(tester, rounds: 2);
  }

  /// The first node of [of] that Tab would stop at.
  static FocusNode nodeIn(Finder of) => FocusManager
      .instance
      .rootScope
      .traversalDescendants
      .firstWhere((node) => _isIn(node.context, of));

  /// Whether the keys are on [of], or on a control in it.
  static bool hasKeys(Finder of) =>
      _isIn(FocusManager.instance.primaryFocus?.context, of);

  static bool _isIn(BuildContext? context, Finder of) {
    if (context == null) return false;
    final around = of.evaluate().toSet();
    var isIn = around.contains(context);
    context.visitAncestorElements((element) {
      isIn = isIn || around.contains(element);
      return !isIn;
    });
    return isIn;
  }

  /// Whether the Mac's focus line is drawn round [control].
  static bool isRinged(WidgetTester tester, Finder control) {
    final ring = find
        .ancestor(of: control, matching: find.byType(FocusRing))
        .first;
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: ring, matching: find.byType(DecoratedBox)).first,
    );
    return (box.decoration as BoxDecoration).border != null;
  }

  /// Mounts [page] over another as a phone or Windows has it: a route of its
  /// own, without the Mac's layout.
  Future<void> pumpPhone(WidgetTester tester, Widget page) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      provide(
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
        MaterialPageRoute<void>(builder: (_) => page),
      ),
    );
    await settle(tester);
  }

  Finder rowOf(SettingsHubRow row) =>
      find.bySemanticsIdentifier(row.identifier);

  Finder get panel => find.bySemanticsIdentifier(SemanticsIds.settingsPanel);

  /// The pages read a database, which answers in real time alone.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  static int depthOf(SettingsPanelRoute route) =>
      route.pages.stackOf(ShellColumn.detail).length;
}
