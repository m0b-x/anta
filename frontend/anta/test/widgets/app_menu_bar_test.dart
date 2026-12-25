import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/text_zoom.dart';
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
    zoom = TextZoom(keep: (_) async {});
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
    builder: (context, child) =>
        AppMenuBar(window: MacWindow(), zoom: zoom, child: child!),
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

  Future<void> pumpShell(WidgetTester tester, {Locale? locale}) async {
    useMacLayout(tester);
    final shell = ShellController(root: const StubPage('root'));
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
      'New Event from Template ▸ | *Close Window ⌘w · Save ⌘s | '
      'Import… · Send a Copy… · Export Events (.ics)…',
    );
    expect(
      read('Edit'),
      'Undo ⌘z · Redo ⇧⌘z | Cut ⌘x · Copy ⌘c · Paste ⌘v · Select All ⌘a | '
      'Search All Notes… ⌥⌘f · Find in Note… ⌘f · Find & Replace… · '
      'Find Next ⌘g · Find Previous ⇧⌘g',
    );
    expect(
      read('Format'),
      'Bold ⌘b · Italic ⌘i | Checkbox ⇧⌘l · Bulleted List ⇧⌘7 · '
      'Numbered List ⇧⌘9 | Your Shortcuts ▸',
    );
    expect(
      read('View'),
      'Hide Sidebar ⌃⌘s · Hide Day Column ⌥⌘i | '
      'Month ⌘1 · 2 Weeks ⌘2 · Week ⌘3 | Preview Note ⇧⌘p | '
      '*Zoom In ⌘+ · *Zoom Out ⌘- · *Actual Size ⌘0 | <toggleFullScreen>',
    );
    expect(
      read('Go'),
      'Back ⌘[ · Forward ⌘] | '
      'Today ⌘t · Previous ⌘← · Next ⌘→ · Go to Date… ⇧⌘t | '
      '*Calendar · *Overview · *Report · *Checks · *Categories · *Alerts | '
      '*All notes · *Recent · *Counters · *Charts',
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

  testWidgets('under a dialog only the text items, the Window menu and the '
      'system\'s own are left, and Undo is the field\'s, not the page\'s', (
    tester,
  ) async {
    await pumpShell(tester);
    final ran = <String>[];
    addTearDown(
      commands.publish({
        AppCommandId.newNote: AppCommandBinding(invoke: () => ran.add('note')),
        AppCommandId.undo: AppCommandBinding(invoke: () => ran.add('undo')),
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
    expect(usable(), ['ANTA']);
    expect(read('ANTA'), contains('<quit>'));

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

  testWidgets('Edit works on the focused field through the text intents', (
    tester,
  ) async {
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
    await tester.pumpWidget(
      app(
        home: Scaffold(
          body: TextField(controller: field, focusNode: focus),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Select All'), isFalse);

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

    focus.unfocus();
    await tester.pumpAndSettle();
    expect(enabled('Edit', 'Select All'), isFalse);
  });

  testWidgets('another language titles the menus anew, the system\'s items '
      'first', (tester) async {
    await pumpShell(tester);
    expect(systemTitles, {
      'hide:': 'Hide ANTA',
      'hideOtherApplications:': 'Hide Others',
      'terminate:': 'Quit ANTA',
      'performMiniaturize:': 'Minimize',
      'performZoom:': 'Zoom',
      'arrangeInFront:': 'Bring All to Front',
    });
    expect(log.first, MacWindow.systemTitlesMethod);

    log.clear();
    await pumpShell(tester, locale: const Locale('de'));
    expect(systemTitles!['terminate:'], 'ANTA beenden');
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
        const StubPage('settings'),
        destination: settingsPlace,
      ),
    );
    await tester.pumpAndSettle();
    expect(enabled('Go', 'Calendar'), isFalse);
    expect(enabled('Go', 'Back'), isTrue);
    expect(enabled('Go', 'Forward'), isFalse);

    await choose(tester, ['Go', 'Back']);
    expect(find.text('page settings'), findsNothing);
    expect(enabled('Go', 'Calendar'), isTrue);
    expect(enabled('Go', 'Back'), isFalse);
  });

  testWidgets('About opens the drawer\'s dialog, and the window comes back '
      'first when it is hidden', (tester) async {
    await pumpShell(tester);
    await choose(tester, ['ANTA', 'About ANTA']);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.aboutDialog),
      findsOneWidget,
    );
    expect(log, isNot(contains(MacWindow.showMethod)));
    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    final about = line(['ANTA', 'About ANTA'])['id'];
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await messenger.handlePlatformMessage(
      SystemChannels.menu.name,
      SystemChannels.menu.codec.encodeMethodCall(
        MethodCall('Menu.selectedCallback', about),
      ),
      (_) {},
    );
    expect(log, contains(MacWindow.showMethod));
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
      'TextZoom.instance.restore(await settings.getMacTextZoom());',
    );
    expect(restored, isPositive);
    expect(restored, lessThan(source.indexOf('_showOnboarding = !completed')));
  });
}

/// The shortcut of [line] as a menu draws it, letters as AppKit is handed them.
String _keys(Map<Object?, Object?> line) {
  final trigger = line['shortcutTrigger'] as int?;
  if (trigger == null) return '';
  final modifiers = line['shortcutModifiers']! as int;
  final key = switch (LogicalKeyboardKey.findKeyByKeyId(trigger)) {
    LogicalKeyboardKey.arrowLeft => '←',
    LogicalKeyboardKey.arrowRight => '→',
    _ => String.fromCharCode(trigger),
  };
  return ' ${[if (modifiers & 8 != 0) '⌃', if (modifiers & 4 != 0) '⌥', if (modifiers & 2 != 0) '⇧', if (modifiers & 1 != 0) '⌘'].join()}$key';
}
