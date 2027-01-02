import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/widgets/app_command_scope.dart';
import 'package:anta/widgets/app_menu_bar.dart';
import 'package:anta/widgets/app_shell.dart';

import '../support/mac_layout_variant.dart';
import 'support/shell_harness.dart';

/// The menu bar as Flutter's plugin is handed it, over the app's own
/// registry. What AppKit makes of it, no widget test can see.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const windowChannel = MethodChannel(MacWindow.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final commands = AppCommands.instance;

  /// The menus set last, and how often they were.
  List<Map<Object?, Object?>> menus = const [];
  var timesSet = 0;

  /// What the window heard, and the menus between.
  final log = <String>[];
  Map<Object?, Object?>? systemTitles;
  final checks = <Object?>[];
  late TextZoom zoom;
  var onboarding = false;

  setUp(() {
    onboarding = false;
    menus = const [];
    timesSet = 0;
    log.clear();
    systemTitles = null;
    checks.clear();
    SharedPreferences.setMockInitialValues({});
    zoom = TextZoom();
    messenger.setMockMethodCallHandler(SystemChannels.menu, (call) async {
      if (call.method != 'Menu.setMenus') return null;
      final window = (call.arguments as Map<Object?, Object?>)['0']! as List;
      menus = window.cast<Map<Object?, Object?>>();
      timesSet++;
      log.add('menus');
      return null;
    });
    messenger.setMockMethodCallHandler(windowChannel, (call) async {
      log.add(call.method);
      if (call.method == MacWindow.systemTitlesMethod) {
        systemTitles = call.arguments as Map<Object?, Object?>;
      }
      if (call.method == MacWindow.checkMenuItemsMethod) {
        checks.add(call.arguments);
      }
      return null;
    });
  });
  tearDown(() {
    messenger
      ..setMockMethodCallHandler(SystemChannels.menu, null)
      ..setMockMethodCallHandler(windowChannel, null);
  });

  Widget app({
    Widget? home,
    ShellController? shell,
    Locale locale = const Locale('en'),
  }) => MaterialApp(
    navigatorKey: AppNavigator.navigatorKey,
    navigatorObservers: [AppNavigator.routeObserver, AppMenuBar.routes],
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    builder: (context, child) => BlocProvider<ImportExportBloc>(
      create: (_) => ImportExportBloc(service: NoImportExport()),
      child: AppMenuBar(window: MacWindow(), zoom: zoom, child: child!),
    ),
    home: shell == null ? home ?? const StubPage('home') : null,
    onGenerateRoute: shell == null
        ? null
        : (settings) => ShellHomeRoute(
            settings: settings,
            // Read anew at each rebuild of the app, as `main.dart`'s is.
            builder: (_) => onboarding
                ? const StubPage('onboarding')
                : AppShell(controller: shell),
          ),
  );

  Future<void> pumpShell(
    WidgetTester tester, {
    Locale? locale,
    Map<Enum, PlaceRule> places = const {},
  }) async {
    useMacLayout(tester);
    final shell = ShellController(
      root: const StubPage('root'),
      places: {...shellPlaces, ...places},
    );
    addTearDown(shell.dispose);
    await tester.pumpWidget(
      app(shell: shell, locale: locale ?? const Locale('en')),
    );
    await tester.pumpAndSettle();
  }

  List<Map<Object?, Object?>> linesOf(Map<Object?, Object?> menu) =>
      (menu['children']! as List).cast<Map<Object?, Object?>>();

  /// The line at [path], titles from the bar down.
  Map<Object?, Object?> line(List<String> path) {
    var lines = menus;
    late Map<Object?, Object?> found;
    for (final title in path) {
      found = lines.singleWhere((line) => line['label'] == title);
      lines = found['children'] == null ? const [] : linesOf(found);
    }
    return found;
  }

  bool enabled(String menu, String title) =>
      line([menu, title])['enabled']! as bool;

  Future<void> choose(WidgetTester tester, List<String> path) async {
    await messenger.handlePlatformMessage(
      SystemChannels.menu.name,
      SystemChannels.menu.codec.encodeMethodCall(
        MethodCall('Menu.selectedCallback', line(path)['id']),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  /// [menu] as it reads: a line each, with what is enabled marked, the
  /// system's items by their type and `|` for a separator.
  String read(String menu) => [
    for (final line in linesOf(line([menu])))
      if (line['isDivider'] == true)
        '|'
      else if (line['platformProvidedMenu'] case final int type)
        '<${PlatformProvidedMenuItemType.values[type].name}>'
      else
        '${line['enabled'] == true ? '*' : ''}${line['label']}'
            '${line['children'] == null ? '' : ' ▸'}'
            '${_keys(line)}',
  ].join(' · ').replaceAll(' · | · ', ' | ');

  testWidgets('hands over the eight menus, each item with its shortcut, and '
      'enables what the app answers itself', (tester) async {
    await pumpShell(tester);

    expect(menus.map((menu) => menu['label']), [
      'ANTA',
      'File',
      'Edit',
      'Format',
      'View',
      'Go',
      'Window',
      'Help',
    ]);
    expect(
      read('ANTA'),
      '*About ANTA | *Settings… ⌘, | <hide> · <hideOtherApplications> | <quit>',
    );
    expect(
      read('File'),
      'New Note ⌘n · New Folder ⇧⌘n · New Event ⌥⌘n · '
      'New Event from Template ▸ · New Check | *Close Window ⌘w · Save ⌘s | '
      'Rename… · Move to Folder… · Label ▸ | '
      'Import… · Send a Copy… · Export Events (.ics)…',
    );
    expect(
      read('Edit'),
      'Undo ⌘z · Redo ⇧⌘z | '
      'Cut ⌘x · Copy ⌘c · Paste ⌘v · Delete ⌘⌫ · Select All ⌘a | '
      '*Search All Notes… ⌥⌘f · Find in Note… ⌘f · Find & Replace… · '
      'Find Next ⌘g · Find Previous ⇧⌘g',
    );
    expect(
      read('Format'),
      'Bold ⌘b · Italic ⌘i | Checkbox ⇧⌘l · Bulleted List ⇧⌘7 · '
      'Numbered List ⇧⌘9 | Your Shortcuts ▸',
    );
    expect(
      read('View'),
      '*Hide Sidebar ⌃⌘s · Hide Day Column ⌥⌘i | '
      'Month ⌘1 · 2 Weeks ⌘2 · Week ⌘3 | '
      'Sort Notes By ▸ · Sort Folders By ▸ · Refresh ⌘r | Preview Note ⇧⌘p | '
      '*Zoom In ⌘+ · *Zoom Out ⌘- · *Actual Size ⌘0 | <toggleFullScreen>',
    );
    expect(
      read('Go'),
      'Back ⌘[ · Forward ⌘] | '
      'Today ⌘t · Previous ⌘← · Next ⌘→ · Go to Date… ⇧⌘t | '
      '*Calendar · *Overview · *Report · *Checks · *Categories · *Alerts | '
      '*All Notes · *Recent · *Counters · *Charts',
    );
    expect(
      read('Window'),
      '<minimizeWindow> · <zoomWindow> | *ANTA | <arrangeWindowsInFront>',
    );
    expect(read('Help'), '*How to use ANTA');
  });

  testWidgets('a published command is enabled and run by its item, a checked '
      'one checked, until it is withdrawn', (tester) async {
    await pumpShell(tester);
    final ran = <String>[];
    var isMonth = false;
    final withdraw = commands.publish({
      AppCommandId.newNote: AppCommandBinding(invoke: () => ran.add('note')),
      AppCommandId.showMonth: AppCommandBinding(
        invoke: () => ran.add('month'),
        isChecked: () => isMonth,
      ),
    });
    await tester.pumpAndSettle();
    expect(enabled('File', 'New Note'), isTrue);
    expect(enabled('File', 'New Folder'), isFalse);
    expect(checks, isEmpty);
    await choose(tester, ['File', 'New Note']);
    expect(ran, ['note']);

    isMonth = true;
    commands.refresh();
    await tester.pumpAndSettle();
    expect(checks, [
      [
        ['View', 'Month'],
      ],
    ]);
    expect(log.last, MacWindow.checkMenuItemsMethod);

    withdraw();
    await tester.pumpAndSettle();
    expect(enabled('File', 'New Note'), isFalse);
    expect(checks, hasLength(1));
  });

  testWidgets('a submenu lists what its page publishes, and runs the line as '
      'it is when chosen', (tester) async {
    await pumpShell(tester);
    final ran = <String>[];
    List<AppCommandChild> templates(String run) => [
      (label: 'Swim', invoke: () => ran.add('$run swim')),
      (label: 'Dentist', invoke: () => ran.add('$run dentist')),
    ];
    var children = templates('old');
    final withdraw = commands.publish({
      AppCommandId.newEventFromTemplate: AppCommandBinding.submenu(
        children: () => children,
      ),
    });
    await tester.pumpAndSettle();
    const submenu = ['File', 'New Event from Template'];
    expect(linesOf(line(submenu)).map((line) => line['label']), [
      'Swim',
      'Dentist',
    ]);

    final set = timesSet;
    children = templates('new');
    commands.refresh();
    await tester.pumpAndSettle();
    expect(timesSet, set, reason: 'nothing that shows has changed');
    await choose(tester, [...submenu, 'Dentist']);
    expect(ran, ['new dentist']);

    children = const [];
    commands.refresh();
    await tester.pumpAndSettle();
    expect(line(submenu)['enabled'], isFalse);
    withdraw();
  });

  testWidgets('a line of a submenu carries the check of what is in use, and '
      'one that says nothing about it carries none', (tester) async {
    await pumpShell(tester);
    int? inUse;
    addTearDown(
      commands.publish({
        AppCommandId.sortNotes: AppCommandBinding.submenu(
          children: () => [
            (label: 'Name', invoke: () {}),
            (label: 'Created', invoke: () {}),
          ],
          checkedChild: () => inUse,
        ),
        AppCommandId.newEventFromTemplate: AppCommandBinding.submenu(
          children: () => [(label: 'Swim', invoke: () {})],
        ),
      }),
    );
    await tester.pumpAndSettle();
    expect(checks, isEmpty);

    for (final (at, name) in ['Name', 'Created'].indexed) {
      inUse = at;
      commands.refresh();
      await tester.pumpAndSettle();
      expect(checks.last, [
        ['View', 'Sort Notes By', name],
      ]);
      expect(log.last, MacWindow.checkMenuItemsMethod);
    }

    final set = timesSet;
    inUse = null;
    commands.refresh();
    await tester.pumpAndSettle();
    expect(timesSet, set + 1, reason: 'new menus take the check off');
    expect(checks, hasLength(2));
  });

  testWidgets('under a dialog the window\'s own two and what the field '
      'answers are left, and a sidebar that is hidden still reads so', (
    tester,
  ) async {
    await pumpShell(tester);
    final ran = <String>[];
    addTearDown(
      commands.publish({
        AppCommandId.newNote: AppCommandBinding(invoke: () => ran.add('note')),
        AppCommandId.undo: AppCommandBinding(invoke: () => ran.add('undo')),
        AppCommandId.hideSidebar: AppCommandBinding(
          invoke: () => ran.add('sidebar'),
          isChecked: () => true,
        ),
      }),
    );
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Undo'), isTrue);

    unawaited(
      showDialog<void>(
        context: AppNavigator.navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(content: Text('dialog')),
      ),
    );
    await tester.pumpAndSettle();
    List<String> usable() => [
      for (final menu in menus)
        for (final line in linesOf(menu))
          if (line['enabled'] == true && line['label'] != null)
            '${line['label']}',
    ];
    expect(usable(), ['Close Window', 'ANTA']);
    expect(read('ANTA'), contains('<quit>'));
    expect(enabled('View', 'Show Sidebar'), isFalse);
    log.clear();
    await choose(tester, ['File', 'Close Window']);
    expect(log, [MacWindow.closeWindowMethod]);

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    unawaited(
      showDialog<void>(
        context: AppNavigator.navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(content: TextField(autofocus: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(usable(), [
      'Close Window',
      'Undo',
      'Redo',
      'Cut',
      'Copy',
      'Paste',
      'Select All',
      'ANTA',
    ]);
    await choose(tester, ['Edit', 'Undo']);
    expect(ran, isEmpty);

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(enabled('File', 'New Note'), isTrue);
    await choose(tester, ['Edit', 'Undo']);
    expect(ran, ['undo']);
  });

  testWidgets('Edit works on the focused field through the text intents, '
      'before any page that answers the same', (tester) async {
    useMacLayout(tester);
    final clipboard = <String?>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard.add(
          (call.arguments as Map<Object?, Object?>)['text'] as String?,
        );
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final field = TextEditingController(text: 'squat');
    addTearDown(field.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final ran = <String>[];
    await tester.pumpWidget(
      app(
        home: AppCommandScope(
          commands: {
            AppCommandId.cut: AppCommandBinding(invoke: () => ran.add('cut')),
          },
          child: Scaffold(
            body: TextField(controller: field, focusNode: focus),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Select All'), isFalse);
    expect(enabled('Edit', 'Cut'), isTrue);

    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Select All'), isTrue);
    await choose(tester, ['Edit', 'Select All']);
    expect(
      field.selection,
      const TextSelection(baseOffset: 0, extentOffset: 5),
    );
    await choose(tester, ['Edit', 'Cut']);
    expect(clipboard, ['squat']);
    expect(field.text, isEmpty);
    expect(ran, isEmpty);

    focus.unfocus();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Select All'), isFalse);
    await choose(tester, ['Edit', 'Cut']);
    expect(ran, ['cut']);
  });

  testWidgets('Edit works on a selectable text, which takes no typing', (
    tester,
  ) async {
    useMacLayout(tester);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      app(
        home: SelectionArea(focusNode: focus, child: const Text('squat')),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Copy'), isFalse);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Copy'), isTrue);
    expect(enabled('Edit', 'Select All'), isTrue);
    expect(enabled('Edit', 'Cut'), isFalse);
    expect(enabled('Edit', 'Paste'), isFalse);
  });

  testWidgets('what a text that takes no typing cannot do is disabled, and '
      'does not run on its page', (tester) async {
    useMacLayout(tester);
    final (area, field) = (FocusNode(), FocusNode());
    addTearDown(area.dispose);
    addTearDown(field.dispose);
    const six = ['Undo', 'Redo', 'Cut', 'Copy', 'Paste', 'Select All'];
    List<String> usable() => [
      for (final title in six)
        if (enabled('Edit', title)) title,
    ];
    await tester.pumpWidget(
      app(
        home: AppCommandScope(
          commands: {
            for (final id in const [
              AppCommandId.undo,
              AppCommandId.redo,
              AppCommandId.cut,
              AppCommandId.copy,
              AppCommandId.paste,
              AppCommandId.selectAll,
            ])
              id: AppCommandBinding(invoke: () {}),
          },
          child: Scaffold(
            body: Column(
              children: [
                SelectionArea(focusNode: area, child: const Text('squat')),
                SelectableText('ABCD', focusNode: field),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(usable(), six);
    for (final text in [area, field]) {
      text.requestFocus();
      await tester.pumpAndSettle();
      expect(text.hasPrimaryFocus, isTrue);
      expect(usable(), ['Copy', 'Select All']);
    }
  });

  testWidgets('a field beneath a popup that takes no keys answers nothing', (
    tester,
  ) async {
    useMacLayout(tester);
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpWidget(
      app(
        home: Scaffold(body: TextField(focusNode: field)),
      ),
    );
    field.requestFocus();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Paste'), isTrue);

    unawaited(
      showGeneralDialog<void>(
        context: AppNavigator.navigatorKey.currentContext!,
        requestFocus: false,
        pageBuilder: (_, _, _) => const Text('menu'),
      ),
    );
    await tester.pumpAndSettle();
    expect(field.hasPrimaryFocus, isTrue);
    expect(enabled('Edit', 'Paste'), isFalse);
    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Paste'), isTrue);
  });

  testWidgets('a text whose action throws when it is asked costs that item '
      'and no other', (tester) async {
    useMacLayout(tester);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    await tester.pumpWidget(
      app(
        home: Actions(
          actions: {CopySelectionTextIntent: _FailingAction()},
          child: Scaffold(
            body: SelectionArea(focusNode: focus, child: const Text('squat')),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    FlutterError.onError = report;
    expect(focus.hasPrimaryFocus, isTrue);
    expect(reported, isNotEmpty);
    expect(reported, everyElement(isStateError));
    expect(enabled('Edit', 'Copy'), isFalse);
    expect(enabled('Edit', 'Select All'), isTrue);
    expect(enabled('File', 'Close Window'), isTrue);
  });

  testWidgets('the keys going from field to field set no menu', (tester) async {
    useMacLayout(tester);
    final (one, two) = (FocusNode(), FocusNode());
    addTearDown(one.dispose);
    addTearDown(two.dispose);
    await tester.pumpWidget(
      app(
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: one),
              TextField(focusNode: two),
            ],
          ),
        ),
      ),
    );
    one.requestFocus();
    await tester.pumpAndSettle();
    final set = timesSet;
    for (final field in [two, one, two]) {
      field.requestFocus();
      await tester.pumpAndSettle();
      expect(field.hasPrimaryFocus, isTrue);
    }
    expect(timesSet, set);
  });

  testWidgets('a binding that throws costs its own item and no other', (
    tester,
  ) async {
    await pumpShell(tester);
    Never fail() => throw StateError('gone');
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    final withdraw = commands.publish({
      AppCommandId.newNote: AppCommandBinding(invoke: () {}, isEnabled: fail),
      AppCommandId.showMonth: AppCommandBinding(invoke: () {}, isChecked: fail),
      AppCommandId.yourShortcuts: AppCommandBinding.submenu(children: fail),
      AppCommandId.newFolder: AppCommandBinding(invoke: () {}),
    });
    await tester.pumpAndSettle();
    withdraw();
    FlutterError.onError = report;
    expect(reported, everyElement(isStateError));
    expect(reported.length, greaterThanOrEqualTo(3));
    expect(enabled('File', 'New Note'), isFalse);
    expect(enabled('View', 'Month'), isFalse);
    expect(enabled('Format', 'Your Shortcuts'), isFalse);
    expect(enabled('File', 'New Folder'), isTrue);
  });

  testWidgets('the two Hide items read Show while what they hide is hidden, '
      'and show no check', (tester) async {
    await pumpShell(tester);
    var hidden = false;
    final binding = AppCommandBinding(
      invoke: () => hidden = !hidden,
      isChecked: () => hidden,
    );
    addTearDown(
      commands.publish({
        AppCommandId.hideSidebar: binding,
        AppCommandId.hideDayColumn: binding,
      }),
    );
    await tester.pumpAndSettle();
    await choose(tester, ['View', 'Hide Sidebar']);
    commands.refresh();
    await tester.pumpAndSettle();
    expect(
      read('View'),
      startsWith('*Show Sidebar ⌃⌘s · *Show Day Column ⌥⌘i'),
    );
    expect(checks, isEmpty);
    await choose(tester, ['View', 'Show Day Column']);
    commands.refresh();
    await tester.pumpAndSettle();
    expect(enabled('View', 'Hide Sidebar'), isTrue);
  });

  testWidgets('an item reads what the page shown calls it, in both of its '
      'states, and under what is over the page too; its own again without it', (
    tester,
  ) async {
    await pumpShell(tester);
    var hidden = false;
    void toggle() {
      hidden = !hidden;
      commands.refresh();
    }

    final withdraw = commands.publish({
      AppCommandId.hideDayColumn: AppCommandBinding(
        invoke: toggle,
        isChecked: () => hidden,
        title: (l10n) => l10n.menuHideYearColumn,
        checkedTitle: (l10n) => l10n.menuShowYearColumn,
      ),
      // One name alone: its tick says the rest.
      AppCommandId.hideSidebar: AppCommandBinding(
        invoke: () {},
        isChecked: () => hidden,
        title: (l10n) => l10n.noCheckOpen,
      ),
    });
    await tester.pumpAndSettle();
    const own = 'Hide Day Column';
    expect(read('View'), isNot(contains(own)));
    expect(
      read('View'),
      startsWith('*No check open ⌃⌘s · *Hide Year Column ⌥⌘i'),
      reason: 'the keys are the item\'s',
    );
    expect(checks, isEmpty);

    await choose(tester, ['View', 'Hide Year Column']);
    expect(
      read('View'),
      startsWith('*No check open ⌃⌘s · *Show Year Column ⌥⌘i'),
    );
    expect(checks, [
      [
        ['View', 'No check open'],
      ],
    ]);

    unawaited(
      showDialog<void>(
        context: tester.element(find.text('page root')),
        builder: (_) => const Text('over it'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      read('View'),
      startsWith('No check open ⌃⌘s · Show Year Column ⌥⌘i'),
    );

    withdraw();
    await tester.pumpAndSettle();
    expect(read('View'), startsWith('Hide Sidebar ⌃⌘s · Hide Day Column ⌥⌘i'));
  });

  testWidgets('another language titles the menus anew, the system\'s items '
      'first', (tester) async {
    await pumpShell(tester);
    expect(systemTitles, {
      'titles': {
        'hide:': 'Hide ANTA',
        'hideOtherApplications:': 'Hide Others',
        'terminate:': 'Quit ANTA',
        'toggleFullScreen:': 'Enter Full Screen',
        'performMiniaturize:': 'Minimize',
        'performZoom:': 'Zoom',
        'arrangeInFront:': 'Bring All to Front',
      },
      'inFullScreen': {'toggleFullScreen:': 'Exit Full Screen'},
    });
    expect(log.first, MacWindow.systemTitlesMethod);

    log.clear();
    await pumpShell(tester, locale: const Locale('de'));
    expect(systemTitles!['titles'], containsPair('terminate:', 'ANTA beenden'));
    expect(log, [MacWindow.systemTitlesMethod, 'menus']);
    expect(menus.map((menu) => menu['label']), [
      'ANTA',
      'Ablage',
      'Bearbeiten',
      'Format',
      'Darstellung',
      'Gehe zu',
      'Fenster',
      'Hilfe',
    ]);
  });

  testWidgets('Go opens a section while the shell is in front, and Back leaves '
      'a page over it', (tester) async {
    await pumpShell(tester);
    unawaited(
      AppNavigator.rootPush<void>(
        const StubPage('permissions'),
        destination: overWindowPlace,
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Go', 'Calendar'), isFalse);
    expect(enabled('Go', 'Back'), isTrue);
    expect(enabled('Go', 'Forward'), isFalse);

    await choose(tester, ['Go', 'Back']);
    expect(find.text('page permissions'), findsNothing);
    expect(enabled('Go', 'Calendar'), isTrue);
    expect(enabled('Go', 'Back'), isFalse);
  });

  testWidgets('Settings… is off while it is open, and Back takes a page of its '
      'pane and never the panel', (tester) async {
    await pumpShell(tester);
    expect(enabled('ANTA', 'Settings…'), isTrue);
    unawaited(
      AppNavigator.rootPush<void>(
        const StubPage('settings'),
        destination: const NavDestination(NavDestinationKind.calendarSettings),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('ANTA', 'Settings…'), isFalse);
    expect(enabled('Go', 'Calendar'), isFalse);
    expect(enabled('Go', 'Back'), isFalse);

    unawaited(
      AppNavigator.push<void>(
        tester.element(find.text('page settings')),
        const StubPage('deeper'),
        destination: const NavDestination(NavDestinationKind.reportSettings),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Go', 'Back'), isTrue);
    await choose(tester, ['Go', 'Back']);
    expect(find.text('page deeper'), findsNothing);
    expect(find.text('page settings'), findsOneWidget);
    expect(enabled('Go', 'Back'), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('page settings'), findsNothing);
    expect(enabled('ANTA', 'Settings…'), isTrue);
  });

  testWidgets('Back goes back in a column, and is there as soon as a page is '
      'put over another in it', (tester) async {
    await pumpShell(
      tester,
      places: {UnstampedPage.check: (_) => PagePlace.deeper},
    );
    expect(enabled('Go', 'Back'), isFalse);
    unawaited(
      AppNavigator.rootPush<void>(
        const StubPage('deeper'),
        kind: UnstampedPage.check,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('page deeper'), findsOneWidget);
    expect(enabled('Go', 'Back'), isTrue);
    expect(enabled('Go', 'Calendar'), isTrue, reason: 'no route is over it');

    await choose(tester, ['Go', 'Back']);
    expect(find.text('page deeper'), findsNothing);
    expect(find.text('page root'), findsOneWidget);
    expect(enabled('Go', 'Back'), isFalse);
  });

  testWidgets('About opens the drawer\'s dialog', (tester) async {
    await pumpShell(tester);
    await choose(tester, ['ANTA', 'About ANTA']);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.aboutDialog),
      findsOneWidget,
    );
    expect(log, isNot(contains(MacWindow.showMethod)));
  });

  testWidgets('a command of a page\'s brings a closed window back before it '
      'runs, and Close Window does not', (tester) async {
    await pumpShell(tester);
    addTearDown(
      commands.publish({
        AppCommandId.newNote: AppCommandBinding(invoke: () => log.add('note')),
        AppCommandId.newEventFromTemplate: AppCommandBinding.submenu(
          children: () => [(label: 'Swim', invoke: () => log.add('swim'))],
        ),
      }),
    );
    await tester.pumpAndSettle();
    final ids = [
      for (final path in [
        ['File', 'New Note'],
        ['File', 'New Event from Template', 'Swim'],
        ['View', 'Zoom In'],
        ['Window', 'ANTA'],
        ['File', 'Close Window'],
      ])
        line(path)['id'],
    ];
    // Still resumed: right after ⌘W the app has not heard that it is hidden,
    // and the command brings the window back all the same.
    log.clear();
    for (final id in ids) {
      await messenger.handlePlatformMessage(
        SystemChannels.menu.name,
        SystemChannels.menu.codec.encodeMethodCall(
          MethodCall('Menu.selectedCallback', id),
        ),
        (_) {},
      );
    }
    expect(log, [
      MacWindow.bringBackMethod,
      'note',
      MacWindow.bringBackMethod,
      'swim',
      MacWindow.bringBackMethod,
      MacWindow.showMethod,
      MacWindow.closeWindowMethod,
    ]);
    expect(zoom.value, 1.15);
  });

  testWidgets('one that was disabled since the menu was drawn runs nothing and '
      'leaves the window closed', (tester) async {
    await pumpShell(tester);
    var isEnabled = true;
    var children = [(label: 'Swim', invoke: () => log.add('swim'))];
    addTearDown(
      commands.publish({
        AppCommandId.newNote: AppCommandBinding(
          invoke: () => log.add('note'),
          isEnabled: () => isEnabled,
        ),
        AppCommandId.newEventFromTemplate: AppCommandBinding.submenu(
          children: () => children,
        ),
      }),
    );
    await tester.pumpAndSettle();
    expect(enabled('File', 'New Note'), isTrue);
    log.clear();
    isEnabled = false;
    children = [(label: 'Run', invoke: () => log.add('run'))];
    await choose(tester, ['File', 'New Note']);
    await choose(tester, ['File', 'New Event from Template', 'Swim']);
    expect(log, isEmpty);
  });

  testWidgets('of a hidden window the page and the field that had the keys '
      'last still answer', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    await pumpShell(
      tester,
      places: {
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.note: (_) => PagePlace.detail,
      },
    );
    Future<void> open(NavDestination place, String name, Widget child) async {
      unawaited(
        AppNavigator.rootPush<void>(
          AppCommandScope(
            commands: {
              AppCommandId.save: AppCommandBinding(invoke: () => log.add(name)),
              if (name == 'detail')
                AppCommandId.bold: AppCommandBinding(
                  invoke: () => log.add('bold'),
                  isEnabled: () => AppCommands.hasKeys(field),
                ),
            },
            child: Scaffold(body: child),
          ),
          destination: place,
        ),
      );
      await tester.pumpAndSettle();
    }

    await open(allNotesPlace, 'list', const SizedBox());
    await open(
      NavDestination.note(noteId: 'n1', folderId: 'f1'),
      'detail',
      TextField(focusNode: field),
    );
    expect(enabled('Format', 'Bold'), isFalse);
    field.requestFocus();
    await tester.pumpAndSettle();
    expect(enabled('Format', 'Bold'), isTrue);

    // The app on macOS listens from its start; a test's focus manager is
    // built before it is one.
    FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final set = timesSet;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    // No frame comes while it is hidden.
    await tester.idle();
    expect(field.hasFocus, isFalse);
    expect(FocusManager.instance.primaryFocus, FocusManager.instance.rootScope);
    log.clear();
    for (final path in [
      ['File', 'Save'],
      ['Format', 'Bold'],
    ]) {
      await messenger.handlePlatformMessage(
        SystemChannels.menu.name,
        SystemChannels.menu.codec.encodeMethodCall(
          MethodCall('Menu.selectedCallback', line(path)['id']),
        ),
        (_) {},
      );
    }
    expect(log, [
      MacWindow.bringBackMethod,
      'detail',
      MacWindow.bringBackMethod,
      'bold',
    ]);
    expect(commands.bindingOf(AppCommandId.paste)!.read().isEnabled, isTrue);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isTrue);
    expect(timesSet, set, reason: 'nothing in the menus has changed');
  });

  testWidgets('neither Settings nor the guide opens over the onboarding, and '
      'both do once it has given way to the shell', (tester) async {
    onboarding = true;
    await pumpShell(tester);
    expect(find.text('page onboarding'), findsOneWidget);
    expect(enabled('ANTA', 'About ANTA'), isTrue);
    expect(enabled('File', 'Close Window'), isTrue);
    expect(enabled('ANTA', 'Settings…'), isFalse);
    expect(enabled('Help', 'How to use ANTA'), isFalse);
    expect(enabled('Go', 'Calendar'), isFalse);

    onboarding = false;
    await pumpShell(tester);
    expect(find.text('page root'), findsOneWidget);
    expect(enabled('ANTA', 'Settings…'), isTrue);
    expect(enabled('Help', 'How to use ANTA'), isTrue);
    expect(enabled('Go', 'Calendar'), isTrue);
  });

  testWidgets('Close Window and Window ▸ ANTA reach the window', (
    tester,
  ) async {
    await pumpShell(tester);
    log.clear();
    await choose(tester, ['File', 'Close Window']);
    await choose(tester, ['Window', 'ANTA']);
    expect(log, [MacWindow.closeWindowMethod, MacWindow.showMethod]);
  });

  testWidgets('Zoom In and Zoom Out are disabled at their ends', (
    tester,
  ) async {
    await pumpShell(tester);
    await choose(tester, ['View', 'Zoom In']);
    expect(zoom.value, 1.15);
    zoom.value = TextZoom.steps.last;
    await tester.pumpAndSettle();
    expect(enabled('View', 'Zoom In'), isFalse);
    expect(enabled('View', 'Zoom Out'), isTrue);
    zoom.value = TextZoom.steps.first;
    await tester.pumpAndSettle();
    expect(enabled('View', 'Zoom In'), isTrue);
    expect(enabled('View', 'Zoom Out'), isFalse);
    await choose(tester, ['View', 'Actual Size']);
    expect(zoom.value, 1.0);
  });

  testWidgets('⌘= zooms in as ⌘+ does, wherever the keys are, and no other '
      'chord of that key', (tester) async {
    await pumpShell(tester);
    Future<bool> press(List<LogicalKeyboardKey> held) async {
      for (final key in held) {
        await tester.sendKeyDownEvent(key);
      }
      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      for (final key in held.reversed) {
        await tester.sendKeyUpEvent(key);
      }
      await tester.pumpAndSettle();
      return handled;
    }

    expect(await press([LogicalKeyboardKey.metaLeft]), isTrue);
    expect(zoom.value, 1.15);
    // The menu's own.
    expect(
      await press([LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.shiftLeft]),
      isFalse,
    );
    expect(await press([]), isFalse);
    expect(zoom.value, 1.15);

    unawaited(
      showDialog<void>(
        context: AppNavigator.navigatorKey.currentContext!,
        builder: (_) => const AlertDialog(content: Text('dialog')),
      ),
    );
    await tester.pumpAndSettle();
    await press([LogicalKeyboardKey.metaLeft]);
    expect(zoom.value, 1.15, reason: 'the item is disabled there');
  });

  testWidgets('off the Mac layout there is no menu bar', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(PlatformMenuBar), findsNothing);
    expect(log, isEmpty);
    expect(commands.bindingOf(AppCommandId.about), isNull);
  });

  // No test pumps the app root, so its wiring is pinned as text, as in
  // `app_shell_wiring_test.dart`.
  test('the app mounts it above all it draws, tells it of the top route, and '
      'takes up the kept zoom before the home shows', () {
    final source = File('lib/main.dart').readAsStringSync();
    expect(
      source,
      matches(
        RegExp(
          r'KeyboardInsetGuard\(\s*'
          r'onSettled: const WindowInsetsResync\(\)\.request,\s*'
          r'child: AppMenuBar\(',
        ),
      ),
    );
    expect(source, contains('if (MacLayout.active) AppMenuBar.routes,'));
    expect(
      source,
      matches(
        RegExp(
          r'child: AppTextZoom\(\s*child: QaMode\.enabled\s*'
          r'\? QaTextScale\(child: child!\)',
        ),
      ),
    );
    final restored = source.indexOf(
      'if (MacLayout.active) await TextZoom.instance.restore();',
    );
    expect(restored, isPositive);
    expect(restored, lessThan(source.indexOf('_showOnboarding = !completed')));
  });
}

class _FailingAction extends Action<CopySelectionTextIntent> {
  @override
  bool isEnabled(CopySelectionTextIntent intent) => throw StateError('gone');

  @override
  void invoke(CopySelectionTextIntent intent) {}
}

/// The shortcut of [line] as a menu draws it, letters as AppKit is handed them.
String _keys(Map<Object?, Object?> line) {
  final trigger = line['shortcutTrigger'] as int?;
  if (trigger == null) return '';
  final modifiers = line['shortcutModifiers']! as int;
  final key = switch (LogicalKeyboardKey.findKeyByKeyId(trigger)) {
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    LogicalKeyboardKey.backspace => '⌫',
    _ => String.fromCharCode(trigger),
  };
  return ' ${[if (modifiers & 8 != 0) '⌃', if (modifiers & 4 != 0) '⌥', if (modifiers & 2 != 0) '⇧', if (modifiers & 1 != 0) '⌘'].join()}$key';
}
