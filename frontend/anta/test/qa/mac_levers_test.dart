import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/qa.dart'
    show
        ClickCommand,
        ErrorsCommand,
        HoverCommand,
        MenuCommand,
        QaCommand,
        QaCommandRunner,
        QaContext,
        QaMarkers,
        TapCommand,
        TargetLookup,
        WaitOutcome,
        WheelCommand,
        WindowCommand,
        parseWindowSize,
        presentMatch;
import '../../tool/qa/src/agent_client.dart';
import '../../tool/qa/src/agent_protocol.dart';
import '../../tool/qa/src/device.dart';
import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/paths.dart';
import '../../tool/qa/src/target.dart';
import '../../tool/qa/src/ui_tree.dart';
import '../../tool/qa/src/vm_service_client.dart';

/// The Mac app's levers as they are typed: what each verb sends its agent,
/// what it refuses before it asks anything, and that a phone is told so.
void main() {
  group('a chord', () {
    Never refuse(String message) => throw UsageFailure(message);

    test('is its modifiers and its last key', () {
      final (:modifiers, :key) = parseChord('cmd+Shift+k', refuse: refuse);
      expect(modifiers, ['cmd', 'shift']);
      expect(key, 'k');
      expect(parseChord('escape', refuse: refuse).modifiers, isEmpty);
    });

    test('ends in a plus sign by the key it is on', () {
      final (:modifiers, :key) = parseChord('cmd++', refuse: refuse);
      expect(modifiers, ['cmd', 'shift']);
      expect(key, '=');
    });

    test('refuses a key held as a modifier, and nothing at all', () {
      for (final bad in ['q+cmd', '', '+']) {
        expect(
          () => parseChord(bad, refuse: refuse),
          throwsA(isA<UsageFailure>()),
          reason: bad,
        );
      }
    });
  });

  test('a window size is two whole numbers of points', () {
    expect(parseWindowSize('1280x800'), (1280, 800));
    expect(parseWindowSize('700×480'), (700, 480));
    for (final bad in ['1280', '1280x', 'x800', '12.5x800', '-1280x800', '']) {
      expect(
        () => parseWindowSize(bad),
        throwsA(isA<UsageFailure>()),
        reason: bad,
      );
    }
  });

  group('the verbs', () {
    test('click sends the button, the count and the keys held', () async {
      final mac = _Mac();
      expect(await mac.run(['click', '10,20']), 0);
      expect(mac.sent.last, containsPair(AgentKeys.op, AgentOps.click));
      expect(mac.sent.last, containsPair(AgentKeys.x, 10));
      expect(mac.sent.last, containsPair(AgentKeys.y, 20));
      expect(mac.sent.last, containsPair(AgentKeys.secondary, false));
      expect(mac.sent.last, containsPair(AgentKeys.count, 1));
      expect(mac.sent.last, containsPair(AgentKeys.modifiers, isEmpty));

      await mac.run(['click', '10,20', '--secondary']);
      expect(mac.sent.last, containsPair(AgentKeys.secondary, true));

      await mac.run(['click', '10,20', '--double', '--mod', 'cmd+shift']);
      expect(mac.sent.last, containsPair(AgentKeys.count, 2));
      expect(
        mac.sent.last,
        containsPair(AgentKeys.modifiers, ['cmd', 'shift']),
      );
    });

    test('click refuses a key that is no modifier', () async {
      final mac = _Mac();
      expect(await mac.run(['click', '10,20', '--mod', 'q']), exitUsage);
      expect(mac.sent, isEmpty);
    });

    test('hover sends the point', () async {
      final mac = _Mac();
      await mac.run(['hover', '10,20']);
      expect(mac.sent.last, containsPair(AgentKeys.op, AgentOps.hover));
      expect(mac.sent.last, containsPair(AgentKeys.x, 10));
    });

    test(
      'wheel scrolls down by default, and only the way it is told',
      () async {
        final mac = _Mac();
        (Object?, Object?) turned() =>
            (mac.sent.last[AgentKeys.dx], mac.sent.last[AgentKeys.dy]);
        await mac.run(['wheel', '10,20']);
        expect(turned(), (0, 300));
        await mac.run(['wheel', '10,20', '--dy=-120']);
        expect(turned(), (0, -120));
        await mac.run(['wheel', '10,20', '--dx', '40']);
        expect(turned(), (40, 0));
      },
    );

    test('hover and wheel refuse what lies off screen, as tap does', () async {
      final mac = _Mac();
      for (final verb in ['hover', 'wheel', 'click']) {
        expect(await mac.run([verb, 'id:far-row']), exitTarget, reason: verb);
        expect(mac.said.last, contains('is off screen'), reason: verb);
      }
      expect(mac.sent, isEmpty);
      expect(await mac.run(['hover', 'id:near-row']), 0);
    });

    test('window click goes through the window with its keys held', () async {
      final mac = _Mac();
      expect(
        await mac.run(['window', 'click', 'id:near-row', '--mod', 'control']),
        0,
      );
      expect(mac.sent.last, containsPair(AgentKeys.op, AgentOps.window));
      expect(
        mac.sent.last,
        containsPair(AgentKeys.action, AgentWindowActions.click),
      );
      expect(mac.sent.last, containsPair(AgentKeys.x, 50));
      expect(mac.sent.last, containsPair(AgentKeys.y, 25));
      expect(mac.sent.last, containsPair(AgentKeys.modifiers, ['control']));
      expect(mac.said.first, startsWith('control clicked 50,25'));

      await mac.run(['window', 'click', '10,20']);
      expect(mac.sent.last, containsPair(AgentKeys.modifiers, isEmpty));
    });

    test('window says when no keyboard types into it', () async {
      final mac = _Mac();
      await mac.run(['window']);
      expect(mac.said.single, startsWith('window: visible  1280x800'));
      mac.key = false;
      await mac.run(['window']);
      expect(mac.said.single, startsWith('window: visible, not key  1280x800'));
    });

    test('window size asks for the size and fails on any other', () async {
      final mac = _Mac()..content = [1280, 800];
      expect(await mac.run(['window', 'size', '1280x800']), 0);
      expect(mac.sent.last, containsPair(AgentKeys.action, 'size'));
      expect(mac.sent.last, containsPair(AgentKeys.width, 1280));
      expect(mac.sent.last, containsPair(AgentKeys.height, 800));
      expect(mac.said.single, contains('1280x800'));

      expect(await mac.run(['window', 'size', '300x200']), exitDevice);
      expect(mac.said.last, contains('asked for 300x200 and got 1280x800'));
    });

    test('window key sends a plain key and one with keys held', () async {
      final mac = _Mac();
      await mac.run(['window', 'key', 'escape']);
      expect(mac.sent.last, containsPair(AgentKeys.name, 'escape'));
      expect(mac.sent.last, containsPair(AgentKeys.modifiers, isEmpty));
      await mac.run(['window', 'key', 'cmd+shift+z']);
      expect(mac.sent.last, containsPair(AgentKeys.name, 'z'));
      expect(
        mac.sent.last,
        containsPair(AgentKeys.modifiers, ['cmd', 'shift']),
      );
    });

    test('window key --hold says how long the key is down', () async {
      final mac = _Mac();
      const press = ['window', 'key', 'cmd+backspace'];
      expect(await mac.run(press), 0);
      expect(mac.sent.last, isNot(contains(AgentKeys.holdMs)));
      expect(await mac.run([...press, '--hold', '1000']), 0);
      expect(mac.sent.last, containsPair(AgentKeys.holdMs, 1000));
    });

    test(
      'window close and show fail when the window stays as it was',
      () async {
        final mac = _Mac()..visible = true;
        expect(await mac.run(['window', 'show']), 0);
        expect(await mac.run(['window', 'close']), exitTarget);
        mac.visible = false;
        expect(await mac.run(['window', 'close']), 0);
        expect(await mac.run(['window', 'show']), exitTarget);
      },
    );

    test('window reopen goes by the system and not by the app, and waits for '
        'the window', () async {
      final mac = _Mac()..visible = false;
      var asked = 0;
      mac.onRequest = (mac) {
        expect(mac.reopened, 1);
        if (++asked == 2) mac.visible = true;
      };
      expect(await mac.run(['window', 'reopen']), 0);
      expect(
        mac.sent,
        everyElement(isNot(contains(AgentKeys.action))),
        reason: 'the agent only reports',
      );
      expect(mac.said.single, startsWith('window: visible  1280x800'));

      mac
        ..visible = false
        ..onRequest = null;
      expect(await mac.run(['window', 'reopen', '--timeout', '0']), exitTarget);
      expect(mac.said.last, contains('is not visible'));
    });

    test('window --expect and --inset judge what it is, once an action is '
        'done', () async {
      final mac = _Mac();
      Future<int?> window(List<String> words) =>
          mac.run(['window', ...words, '--timeout', '0']);
      expect(await window(['--expect', 'visible']), 0);
      expect(await window(['--expect', 'hidden']), exitTarget);
      expect(mac.said.last, contains('is not hidden'));
      expect(await window(['--inset', '79']), 0);
      expect(await window(['--inset', '0']), exitTarget);
      expect(mac.said.last, contains('no leadingInset of 0'));

      // Hidden a moment after the key: Dart writes first.
      var asked = 0;
      mac.onRequest = (mac) => mac.visible = ++asked < 3;
      expect(
        await mac.run(['window', 'key', 'cmd+w', '--expect', 'hidden']),
        0,
      );
      expect(
        mac.sent.where((sent) => sent.containsKey(AgentKeys.action)),
        hasLength(1),
        reason: 'the key is pressed once',
      );
      expect(mac.said.last, startsWith('sent cmd+w  window: hidden'));
    });

    test(
      'window refuses what it does not know before it asks the app',
      () async {
        final mac = _Mac();
        for (final bad in [
          ['window', 'hide'],
          ['window', 'show', 'now'],
          ['window', 'size'],
          ['window', 'size', 'big'],
          ['window', 'key'],
          ['window', 'key', 'q+cmd'],
          ['window', 'key', 'f5'],
          ['window', 'show', '--quits'],
          ['window', 'key', 'cmd+q', '--quits', '--expect', 'hidden'],
          ['window', 'show', '--hold', '500'],
          ['window', 'key', 'a', '--hold', 'long'],
          ['window', 'reopen', 'now'],
          ['window', '--inset', 'wide'],
          ['window', 'click'],
          ['window', 'click', '10,20', '--mod', 'q'],
          ['window', 'show', '--mod', 'cmd'],
          ['window', 'key', 'a', '--nth', '1'],
        ]) {
          expect(await mac.run(bad), exitUsage, reason: bad.join(' '));
        }
        expect(mac.sent, isEmpty);
      },
    );

    test('an unknown key is named, with the ones there are', () async {
      final mac = _Mac();
      expect(await mac.run(['window', 'key', 'cmd+f5']), exitUsage);
      expect(mac.said.last, allOf(contains('"f5"'), contains('escape')));
      expect(mac.sent, isEmpty);
    });

    group('menu', () {
      const view =
          '*✓Month ⌘1 · Week ⌘3 | New from Template ▸ (*Swim · Run) · *Zoom';

      _Mac mac() => _Mac()
        ..menu = [
          {
            'title': 'View',
            'items': [
              {
                'title': 'Month',
                'enabled': true,
                'checked': true,
                'keys': '⌘1',
              },
              {
                'title': 'Week',
                'enabled': false,
                'checked': false,
                'keys': '⌘3',
              },
              {'separator': true},
              {
                'title': 'New from Template',
                'enabled': false,
                'checked': false,
                'keys': '',
                'items': [
                  {'title': 'Swim', 'enabled': true},
                  {'title': 'Run', 'enabled': false},
                ],
              },
              {'title': 'Zoom', 'enabled': true},
            ],
          },
          {'title': 'Help', 'items': <Object>[]},
        ];

      test('prints every menu, or the one it names', () async {
        final app = mac();
        expect(await app.run(['menu']), 0);
        expect(app.sent.last, containsPair(AgentKeys.action, 'menu'));
        expect(app.said, ['View: $view', 'Help: ']);
        await app.run(['menu', 'View']);
        expect(app.said, ['View: $view']);
      });

      test('compares the whole menu, or items of it', () async {
        final app = mac();
        Future<int?> compare(List<String> words) =>
            app.run(['menu', 'View', '--timeout', '0', ...words]);
        expect(await compare(['--is', view]), 0);
        expect(await compare(['--has', 'Week ⌘3', '--has', '*Zoom']), 0);
        expect(await compare(['--has', '*Week ⌘3']), exitTarget);
        expect(app.said.last, contains('has no "*Week ⌘3"'));
        expect(app.said.last, contains('View: $view'));
        expect(await compare(['--is', '*Zoom']), exitTarget);
        expect(await app.run(['menu', 'Go', '--timeout', '0']), exitTarget);
        expect(app.said.last, contains('no menu "Go"; there are View, Help'));
      });

      test('chooses an item by its title', () async {
        final app = mac();
        expect(await app.run(['menu', 'View', '--choose', 'Zoom']), 0);
        expect(app.sent.single, containsPair(AgentKeys.action, 'choose'));
        expect(app.sent.single, containsPair(AgentKeys.menu, 'View'));
        expect(app.sent.single, containsPair(AgentKeys.name, 'Zoom'));
      });

      test('refuses what it cannot do before it asks the app', () async {
        final app = mac();
        for (final bad in [
          ['menu', 'View', 'Help'],
          ['menu', '--has', 'Zoom'],
          ['menu', '--choose', 'Zoom'],
          ['menu', 'View', '--choose', 'Zoom', '--has', 'Zoom'],
        ]) {
          expect(await app.run(bad), exitUsage, reason: bad.join(' '));
        }
        expect(app.sent, isEmpty);
      });
    });

    group('--quits', () {
      const quit = ['window', 'key', 'cmd+q', '--quits'];

      test('is done when the app has taken its answer with it', () async {
        final mac = _Mac()..onRequest = (mac) => mac.lose();
        expect(await mac.run(quit), 0);
        expect(mac.said.last, contains('the app has quit'));
      });

      test('fails on an app that stays up', () async {
        final mac = _Mac();
        expect(await mac.run(quit), exitTarget);
        expect(mac.said.last, contains('still up'));
      });

      test('fails on a key that was never pressed, whatever became of the '
          'app', () async {
        final mac = _Mac()..onRequest = (mac) => mac.running = false;
        mac.unknownOps = true;
        expect(await mac.run(quit), exitDevice);
        expect(mac.said.last, contains('`qa run -d macos`'));
      });

      test('refuses what would ask an app that is gone', () async {
        final mac = _Mac();
        for (final after in [
          ['--wait', 'id:near-row'],
          ['--wait-gone', 'id:near-row'],
          ['--shot', 'gone'],
          ['--dump'],
        ]) {
          expect(await mac.run([...quit, ...after]), exitUsage);
          expect(mac.said.last, contains(after.first));
        }
        expect(mac.sent, isEmpty);
      });

      test('goes with a tap as well, on the Mac alone', () async {
        const tap = ['tap', 'id:near-row', '--quits'];

        final quitting = _Mac()..onRequest = (mac) => mac.lose();
        expect(await quitting.run(tap), 0);
        expect(quitting.said.last, contains('the app has quit'));

        final staying = _Mac();
        expect(await staying.run(tap), exitTarget);
        expect(staying.said.last, contains('still up'));

        final asked = _Mac();
        expect(await asked.run([...tap, '--dump']), exitUsage);
        expect(asked.sent, isEmpty);

        final phone = _Mac(DeviceKind.android);
        expect(await phone.run(tap), exitUsage);
        expect(phone.said.last, startsWith('`tap --quits` is not available'));
        expect(phone.sent, isEmpty);
      });
    });

    test('--settle pauses after what a wait polled for, and not after one that '
        'failed', () async {
      Future<(int?, int)> hover(List<String> then) async {
        final since = Stopwatch()..start();
        final code = await _Mac().run(['hover', 'id:near-row', ...then]);
        return (code, since.elapsedMilliseconds);
      }

      const settle = ['--settle', '1000', '--wait-timeout', '0'];
      for (final (wait, there, not) in [
        ('--wait', 'id:near-row', 'id:nowhere'),
        ('--wait-gone', 'id:nowhere', 'id:near-row'),
      ]) {
        final (done, whole) = await hover([wait, there, ...settle]);
        expect(done, 0, reason: wait);
        expect(whole, greaterThanOrEqualTo(1000), reason: wait);
        final (missed, short) = await hover([wait, not, ...settle]);
        expect(missed, exitTarget, reason: wait);
        // By more than half of the pause, however busy the machine is.
        expect(short, lessThan(whole - 500), reason: wait);
      }
    });

    test('an agent that predates an op is named as the reason', () async {
      final mac = _Mac()..unknownOps = true;
      expect(await mac.run(['hover', '10,20']), exitDevice);
      expect(mac.said.last, contains('`qa run -d macos`'));
    });

    test('a phone has none of them', () async {
      for (final kind in [DeviceKind.android, DeviceKind.ios]) {
        final phone = _Mac(kind);
        for (final words in [
          ['click', '10,20'],
          ['hover', '10,20'],
          ['wheel', '10,20'],
          ['window', 'show'],
          ['window', 'key', 'escape'],
          ['window', 'click', '10,20'],
          ['menu'],
        ]) {
          final reason = '${kind.label}: ${words.join(' ')}';
          expect(await phone.run(words), exitUsage, reason: reason);
          expect(
            phone.said.last,
            startsWith('`${words.first}` is not available on ${kind.label}'),
            reason: reason,
          );
        }
        expect(phone.sent, isEmpty);
      }
    });
  });

  group('errors --strict', () {
    const noise = 'I FirebearStorageCryptoHelper: ready';

    // Away from the host's own run.log, which the verb reads too.
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('anta_qa_mac_'));
    tearDown(() => temp.deleteSync(recursive: true));
    _Mac app() => _Mac(DeviceKind.macos, QaPaths(temp.path));

    test('judges what the app itself reported', () async {
      final mac = app()..errors = [noise, 'boom', 'and again'];
      expect(await mac.run(['errors']), 0);
      expect(await mac.run(['errors', '--strict']), exitTarget);
      expect(mac.said.last, 'the app reported 2 error(s): boom');
    });

    test('passes known noise, and what only the logs hold', () async {
      final mac = app()
        ..errors = [noise]
        ..log = 'flutter: [anta] Exception: an earlier flow';
      expect(await mac.run(['errors', '--strict']), 0);
      expect(mac.said.join('\n'), contains('an earlier flow'));
    });

    test('counts a line beyond the ones it prints', () async {
      final mac = app()..errors = ['boom', for (var i = 0; i < 3; i++) noise];
      expect(await mac.run(['errors', '--strict', '--lines', '2']), exitTarget);
    });

    test('is no verdict of an app that cannot be asked', () async {
      final mac = app()..unknownOps = true;
      expect(await mac.run(['errors']), 0);
      expect(await mac.run(['errors', '--strict']), isNot(0));
    });
  });

  group('markers left by the running app', () {
    late Directory temp;
    late String seed;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('anta_qa_mac_');
      seed = '${temp.path}/seed.json';
      File(seed).writeAsStringSync('{"version": 1, "at": "{{day+1}}"}');
    });

    tearDown(() => temp.deleteSync(recursive: true));

    test(
      'a reset and a seed go in one op, the placeholders resolved',
      () async {
        final mac = _Mac(DeviceKind.macos, QaPaths(temp.path));
        expect(await mac.run(['mark', '--fresh', '--seed', seed]), 0);
        expect(mac.sent.last, containsPair(AgentKeys.op, AgentOps.markers));
        expect(mac.sent.last, containsPair(AgentKeys.reset, true));
        final sent = '${mac.sent.last[AgentKeys.seed]}';
        expect(jsonDecode(sent), containsPair('version', 1));
        expect(sent, isNot(contains('{{')));
      },
    );

    test('nothing asked for sends nothing', () async {
      final mac = _Mac(DeviceKind.macos, QaPaths(temp.path));
      expect(await mac.run(['mark']), 0);
      expect(mac.sent, isEmpty);
    });

    test('an app that is not a QA build is never seeded', () async {
      final mac = _Mac(DeviceKind.macos, QaPaths(temp.path))..qaMode = false;
      expect(await mac.run(['mark', '--fresh']), exitDevice);
      expect(mac.said.last, contains('not a QA build'));
      expect(
        mac.sent.map((m) => m[AgentKeys.op]),
        isNot(contains(AgentOps.markers)),
      );
    });
  });
}

/// The verbs against an app that writes down what it is sent.
class _Mac implements VmServiceClient {
  _Mac([this.kind = DeviceKind.macos, this.paths]);

  final DeviceKind kind;
  final QaPaths? paths;
  final List<Map<String, dynamic>> sent = [];
  final List<String> said = [];

  bool visible = true;

  /// How often the system was asked to open the app again.
  int reopened = 0;
  List<num> content = const [1280, 800];
  bool qaMode = true;
  bool key = true;

  /// The native menu bar, as the agent reports it.
  List<Map<String, Object>> menu = const [];

  /// The process, as the device sees it.
  bool running = true;

  /// The app's own error buffer, and its log.
  List<String> errors = const [];
  String log = '';

  /// What a request does to the app before it answers.
  void Function(_Mac mac)? onRequest;

  /// The app ends with a request under way.
  void lose() {
    running = false;
    throw ConnectionLost();
  }

  /// Answers every op the way an agent does that never heard of it.
  bool unknownOps = false;

  /// The exit code [words] end with; a refusal's message is the last of [said].
  Future<int?> run(List<String> words) async {
    said.clear();
    final runner = QaCommandRunner(
      contextFactory: (results) => _MacContext(results, this, paths: paths),
      commands: [
        ClickCommand(),
        HoverCommand(),
        WheelCommand(),
        WindowCommand(quitPatience: Duration.zero),
        MenuCommand(),
        TapCommand(quitPatience: Duration.zero),
        ErrorsCommand(),
        _MarkVerb(),
      ],
    )..lineSink = (line, {required prefix, required isError}) => said.add(line);
    try {
      return await runner.run(words);
    } on QaException catch (e) {
      said.add(e.message);
      return e.code;
    }
  }

  @override
  Future<String> requestData(
    String message, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final request = jsonDecode(message) as Map<String, dynamic>;
    sent.add(request);
    onRequest?.call(this);
    if (unknownOps) {
      return jsonEncode({
        AgentKeys.ok: false,
        AgentKeys.error: 'unknown op "${request[AgentKeys.op]}"',
        AgentKeys.errorKind: AgentErrorKinds.usage,
      });
    }
    return jsonEncode({
      AgentKeys.ok: true,
      AgentKeys.qaMode: qaMode,
      AgentKeys.isKey: key,
      AgentKeys.list: errors,
      AgentKeys.menu: menu,
      'visible': visible,
      'content': content,
      'leadingInset': 79,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MacContext extends QaContext {
  _MacContext(super.globalResults, this.app, {super.paths});

  final _Mac app;

  @override
  Future<Device> device() async => _Device(app);

  @override
  Future<AgentClient> agent() async =>
      AgentClient(app, appPackage: 'com.alexzamfir.anta');

  @override
  Future<AgentClient?> agentOrNull() => agent();

  static final UiTree _tree = UiTree([
    _row(0, 'near-row', top: 0),
    _row(1, 'far-row', top: 9000, offscreen: true),
  ]);

  @override
  Future<UiTree> dump({bool cache = true}) async => _tree;

  // Nothing is scrolled into view here, as it is not for a `#N` whose dump
  // names no semantics id.
  @override
  Future<TargetLookup> lookup(
    String target, {
    int? nth,
    bool reveal = true,
  }) async => TargetLookup(
    resolved: TargetResolver(_tree).resolve(target, nth: nth),
    tree: _tree,
  );

  // On the tree as it is: nothing comes or goes here.
  @override
  Future<WaitOutcome> pollFor(
    String wanted, {
    required bool gone,
    required Duration timeout,
    int? nth,
  }) async {
    final found = presentMatch(_tree, wanted, gone: gone, nth: nth);
    return WaitOutcome(
      satisfied: gone == (found == null),
      lastTree: _tree,
      found: found,
    );
  }

  // A verb's closing settle asks the driver, which has nothing to wait for.
  @override
  Future<UiDriver> driver() async =>
      AgentClient(app, appPackage: 'com.alexzamfir.anta');
}

/// A row of 100 × 50 pixels at [top], tappable, under the semantics id [id].
UiNode _row(int index, String id, {required int top, bool offscreen = false}) =>
    UiNode(
      index: index,
      parentIndex: -1,
      depth: 0,
      className: 'android.view.View',
      text: '',
      contentDesc: id,
      resourceId: id,
      packageName: 'com.alexzamfir.anta',
      bounds: UiRect(0, top, 100, top + 50),
      clickable: true,
      longClickable: false,
      enabled: true,
      focused: false,
      focusable: false,
      checked: false,
      checkable: false,
      selected: false,
      scrollable: false,
      offscreen: offscreen,
    );

class _Device implements Device {
  _Device(this.app);

  final _Mac app;

  @override
  DeviceKind get kind => app.kind;

  @override
  Future<int?> appPid() async => app.running ? 1 : null;

  @override
  Future<void> bringToFront() async => app.reopened++;

  @override
  String get logName => 'app.log';

  @override
  Future<String> readLog({String? sinceStamp}) async => app.log;

  @override
  String get id => kind.label;

  @override
  String get label => kind.label;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The markers' half of `run` and `relaunch`, with no app to start after it.
class _MarkVerb extends QaCommand with QaMarkers {
  _MarkVerb() {
    addMarkerOptions(argParser);
  }

  @override
  String get name => 'mark';

  @override
  String get description => 'leaves the markers and starts nothing';

  @override
  Future<int> run() async {
    await applyMarkersFromInside(
      context,
      await context.device(),
      await context.agent(),
    );
    return 0;
  }
}
