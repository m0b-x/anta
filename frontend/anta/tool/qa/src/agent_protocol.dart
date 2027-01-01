abstract final class AgentOps {
  static const String info = 'info';
  static const String dump = 'dump';
  static const String tap = 'tap';
  static const String longPress = 'longpress';
  static const String swipe = 'swipe';
  static const String type = 'type';
  static const String key = 'key';
  static const String action = 'action';
  static const String screenshot = 'screenshot';
  static const String errors = 'errors';
  static const String settle = 'settle';
  static const String drag = 'drag';
  static const String perf = 'perf';

  /// Run-time overrides on a driver build: text scale, locale, theme, and
  /// the emulator account the next sign-in takes.
  static const String set = 'set';

  /// Shares an event or a folder of this database with the account's
  /// partner, or makes it private again — through the service call a share
  /// switch will make, since no surface has one yet. The row is named by
  /// its title ([AgentKeys.name]) and kind ([AgentKeys.kind]).
  static const String share = 'share';

  /// Moves a timed event of this database, named by its title
  /// ([AgentKeys.name]), [AgentKeys.minutes] later in its day through the
  /// save the event editor makes: what the other account's phone has to
  /// follow while its app is closed. An older driver build answers
  /// "unknown op".
  static const String moveEvent = 'move-event';

  /// Runs the sync engine's drain-only run now (`SyncEngine.pushNow`, what
  /// a share switch asks for): everything the outbox holds is sent and
  /// nothing is pulled first, the one way a device pass can make a push
  /// meet a version the device has not seen — in front, a device pulls
  /// within a second of the other's push. Answers the run's report
  /// ([AgentKeys.pushedRows] …). An older driver build answers "unknown
  /// op".
  static const String drain = 'drain';

  /// Every entry the platform holds for the app — the alert tier's own
  /// list, whatever database its payload names — with what each payload
  /// says; with [AgentKeys.clear] each is cancelled too. The QA reset's
  /// quiet touches only the QA database's entries, so an entry whose
  /// payload names another one survived it, a stop and a cold boot (the
  /// share pass's partner, 2026-11-14). An older driver build answers
  /// "unknown op".
  static const String platformAlerts = 'platform-alerts';

  /// The Mac app's native window, which nothing in Dart can see: its numbers
  /// and the app's open windows by class, and with [AgentKeys.action] one of
  /// [AgentWindowActions] first. [AgentKeys.x] and [AgentKeys.y], a point like
  /// a tap's, add what AppKit's own hit test answers there. The answer is what
  /// `MainFlutterWindow.swift` reports, in points from the content's top left;
  /// the runner has it in debug builds only.
  static const String window = 'window';

  /// A mouse's click at a point: [AgentKeys.secondary], [AgentKeys.count] and
  /// [AgentKeys.modifiers] say which. An op of its own rather than fields of
  /// [tap], which an older driver build would drop and tap plainly; like
  /// [hover] and [wheel] it answers "unknown op" there, and a usage error on
  /// a phone, which has no pointer.
  static const String click = 'click';

  /// Moves the mouse onto a point and leaves it there.
  static const String hover = 'hover';

  /// Turns the mouse's wheel over a point by [AgentKeys.dx] and
  /// [AgentKeys.dy], in logical pixels as the framework counts a scroll.
  static const String wheel = 'wheel';

  /// Leaves the QA markers for the next launch from inside the app: on macOS
  /// the system lets no other process write its container. With
  /// [AgentKeys.reset] the reset marker, with [AgentKeys.seed] the seed's
  /// JSON; a reset without a seed takes back one no launch consumed. Answers
  /// the markers now waiting ([AgentKeys.pending]) and whether it took one
  /// back ([AgentKeys.discarded]).
  static const String markers = 'markers';

  /// Scrolls the semantics node [AgentNodeKeys.semanticsId] names into view
  /// with `SemanticsAction.showOnScreen`, the action TalkBack uses, so a row
  /// a sheet has scrolled past is reached without a flow-authored swipe.
  static const String reveal = 'reveal';
}

abstract final class AgentKeys {
  static const String op = 'op';
  static const String ok = 'ok';
  static const String error = 'error';
  static const String errorKind = 'kind';
  static const String stack = 'stack';

  static const String x = 'x';
  static const String y = 'y';

  static const String textScale = 'textScale';
  static const String locale = 'locale';
  static const String themeMode = 'themeMode';

  /// `set`: the emulator identity of the next sign-in, `<sub>:<email>`, or
  /// null for the build's own.
  static const String account = 'account';

  /// `share`: what is shared ([AgentShareKinds]), whether it is shared or
  /// made private (a bool, shared when absent), and in the answer the pair
  /// it was shared into (null when made private) and the row's id.
  static const String kind = 'kind';
  static const String on = 'on';
  static const String pair = 'pair';
  static const String rowId = 'rowId';

  /// `window`'s report: whether the window is the one the keyboard types
  /// into. Absent from a build that predates it.
  static const String isKey = 'key';

  /// `window`'s report after [AgentWindowActions.menu]: the native menu bar,
  /// a map for each menu with its `title` and `items`. An item has a `title`,
  /// `enabled`, `checked`, the `keys` it draws and `items` of its own when it
  /// is a submenu, or is a `separator`.
  static const String menu = 'menu';

  /// `move-event`: how far to move the start, and in the answer the minute
  /// of the day it starts at now.
  static const String minutes = 'minutes';

  /// `drain`'s answer, `SyncRunReport`'s fields of the same names: rows the
  /// space acknowledged, envelopes merged, push calls made; the failure
  /// that ended the run and the reason it never reached the space, each by
  /// its enum name and null when there was none.
  static const String pushedRows = 'pushedRows';
  static const String pulledRows = 'pulledRows';
  static const String pushAttempts = 'pushAttempts';
  static const String failure = 'failure';
  static const String skipped = 'skipped';
  static const String x2 = 'x2';
  static const String y2 = 'y2';
  static const String ms = 'ms';
  static const String text = 'text';
  static const String replace = 'replace';
  static const String name = 'name';
  static const String clear = 'clear';

  /// [AgentOps.platformAlerts] at the plugins' own level: the alarm fork's
  /// stop-all and the notifications plugin's cancel-all, which empty their
  /// native stores — the entries a QA reset orphaned and every launch
  /// re-arms, which the alert tier's own list no longer names.
  static const String native = 'native';
  static const String holdMs = 'holdMs';
  static const String action = 'action';
  static const String rss = 'rssBytes';
  static const String firstFrame = 'firstFrame';
  static const String cloud = 'cloud';

  /// `info`: whether the app draws the Mac layout (`MacLayout.active`).
  static const String macLayout = 'macLayout';

  /// `window` and `click`: how many clicks.
  static const String count = 'count';

  /// `window`: whether ⌃ joins the key; read only without [modifiers].
  static const String control = 'control';

  /// `click`, and `window`'s click and key: the keys held down, as
  /// [agentModifierKeys] names them. Absent from a `window` key it means ⌘,
  /// the one form the action had at first; an empty list means none.
  static const String modifiers = 'modifiers';

  /// `click`: the other mouse button.
  static const String secondary = 'secondary';

  /// `wheel`: how far, positive towards the end of the content.
  static const String dx = 'dx';
  static const String dy = 'dy';

  /// `markers`: what to leave for the next launch, and in the answer what
  /// waits now and whether a stale seed was taken back.
  static const String reset = 'reset';
  static const String seed = 'seed';
  static const String pending = 'pending';
  static const String discarded = 'discarded';

  static const String platform = 'platform';
  static const String dpr = 'dpr';
  static const String width = 'width';
  static const String height = 'height';
  static const String logicalWidth = 'logicalWidth';
  static const String logicalHeight = 'logicalHeight';
  static const String lifecycle = 'lifecycle';
  static const String semantics = 'semantics';
  static const String textClient = 'textClient';
  static const String documentsPath = 'documentsPath';
  static const String qaLog = 'qaLog';
  static const String qaOutcomes = 'qaOutcomes';
  static const String qaMode = 'qaMode';
  static const String database = 'database';
  static const String agentVersion = 'agentVersion';
  static const String uptimeMs = 'uptimeMs';

  static const String nodes = 'nodes';
  static const String png = 'png';
  static const String list = 'errors';
  static const String selection = 'selection';
  static const String popped = 'popped';
  static const String frames = 'frames';
  static const String build = 'build';
  static const String raster = 'raster';
  static const String total = 'total';
  static const String jank = 'jank';
  static const String recording = 'recording';
  static const String elapsedMs = 'elapsedMs';
}

abstract final class AgentShareKinds {
  static const String event = 'event';
  static const String folder = 'folder';

  /// Named as the calendar shows it: a built-in by its label in the app's
  /// language, a custom one by its own name.
  static const String category = 'category';

  static const List<String> all = [event, folder, category];
}

/// What [AgentOps.window] can do before it reports.
abstract final class AgentWindowActions {
  /// A click at the point through AppKit's event queue, [AgentKeys.count]
  /// times and under [AgentKeys.modifiers]: the agent's own `tap` starts in
  /// Flutter and so proves nothing about what the window lets through.
  /// Refused while the window is hidden.
  static const String click = 'click';

  /// The key [AgentKeys.name], one of [agentWindowKeys], under
  /// [AgentKeys.modifiers], through AppKit's event queue and with the focused
  /// field on the platform's own text input: the way a menu's shortcut (⌘Q
  /// among them), an Escape and a Return go. Held down for [AgentKeys.holdMs]
  /// it repeats, as a keyboard's does. Refused while the window is not key,
  /// unless ⌘ is held: the menu bar takes those for the app.
  static const String key = 'key';

  /// Makes the content [AgentKeys.width] by [AgentKeys.height] points, both
  /// needed; the report's `content` is the size it got. The window does not
  /// remember it, and refuses in full screen.
  static const String size = 'size';

  /// What the close button does, for full screen, where it lies in a window
  /// of the system's that no [click] reaches. Answers once the window is
  /// hidden, or fails after [agentWindowHideMs]; in the phone's layout the
  /// close ends the app, and the answer with it.
  static const String close = 'close';

  /// `MacWindow.show`, the way back that is not the Dock's.
  static const String show = 'show';

  /// Cancels every open file panel; it is another process's window, and no
  /// other op reaches it.
  static const String cancelPanel = 'cancel-panel';

  /// Adds the menu bar to the report ([AgentKeys.menu]): AppKit's own, which
  /// is what the system made of the one Flutter handed it.
  static const String menu = 'menu';

  /// Chooses the item [AgentKeys.name] of the menu [AgentKeys.menu], both by
  /// title, as a click on it does, and is refused what a click is. A submenu's
  /// is `Submenu ▸ Item`. For the items with no shortcut and those whose
  /// shortcut is the system's.
  static const String choose = 'choose';

  static const List<String> all = [
    click,
    key,
    size,
    close,
    show,
    cancelPanel,
    menu,
    choose,
  ];
}

abstract final class AgentPerfActions {
  static const String start = 'start';
  static const String stop = 'stop';
  static const String read = 'read';
}

/// Splits `cmd+shift+s` into the modifiers it holds and its last key;
/// [refuse] says what is wrong with one that is not such a spec. `cmd++` is
/// `cmd+shift+=`: a plus sign has no key of its own.
({List<String> modifiers, String key}) parseChord(
  String spec, {
  required Never Function(String message) refuse,
}) {
  if (spec.endsWith('++')) {
    final plus = spec.substring(0, spec.length - 2);
    return parseChord('$plus+shift+=', refuse: refuse);
  }
  final parts = [
    for (final part in spec.split('+'))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  if (parts.isEmpty) refuse('a key is needed, got "$spec"');
  final modifiers = parts.sublist(0, parts.length - 1);
  for (final modifier in modifiers) {
    if (!agentModifierKeys.containsKey(modifier.toLowerCase())) {
      refuse(
        '"$modifier" is not a modifier; use '
        '${agentModifierKeys.keys.join(', ')}',
      );
    }
  }
  return (
    modifiers: [for (final modifier in modifiers) modifier.toLowerCase()],
    key: parts.last,
  );
}

const Map<String, String> agentModifierKeys = {
  'ctrl': 'controlLeft',
  'control': 'controlLeft',
  'shift': 'shiftLeft',
  'alt': 'altLeft',
  'option': 'altLeft',
  'meta': 'metaLeft',
  'cmd': 'metaLeft',
  'command': 'metaLeft',
  'win': 'metaLeft',
};

abstract final class AgentNodeKeys {
  static const String index = 'i';
  static const String parent = 'p';
  static const String depth = 'd';
  static const String label = 'l';
  static const String value = 'v';
  static const String hint = 'h';
  static const String tooltip = 't';
  static const String identifier = 'id';
  static const String rect = 'r';
  static const String flags = 'f';

  /// `SemanticsNode.id`: what `reveal` names a node by, since the flat
  /// index `i` is only an order within one dump.
  static const String semanticsId = 'n';
}

abstract final class AgentFlags {
  static const String click = 'click';
  static const String long = 'long';
  static const String scroll = 'scroll';
  static const String focused = 'focused';
  static const String disabled = 'disabled';
  static const String checkable = 'checkable';
  static const String checked = 'checked';
  static const String toggle = 'toggle';
  static const String selected = 'selected';

  /// The framework's `isHidden`: kept in the tree while scrolled out.
  static const String hidden = 'hidden';

  /// The rect lies outside the screen without the framework hiding it (a
  /// route sliding in). Additive within protocol 2: a dump without it reads
  /// as before, with `hidden` covering both kinds.
  static const String offscreen = 'offscreen';
  static const String button = 'button';
  static const String textField = 'textfield';
  static const String header = 'header';
  static const String image = 'image';
  static const String link = 'link';
  static const String slider = 'slider';
  static const String readOnly = 'readonly';
  static const String multiline = 'multiline';
  static const String obscured = 'obscured';
  static const String route = 'route';
}

abstract final class AgentErrorKinds {
  static const String target = 'target';
  static const String usage = 'usage';
  static const String device = 'device';
}

/// The agent's protocol, compiled into the APK: v2 added node ids to the
/// dump and the `reveal` op; v3 the `share` op and `set`'s account.
const int agentProtocolVersion = 3;

/// What to say when the installed agent is older than this tool, or null
/// when it is current. The agent ships inside the driver build, so a tool
/// change alone never updates it.
String? agentVersionMismatch(int installed) => installed >= agentProtocolVersion
    ? null
    : 'installed agent is v$installed, this tool needs v$agentProtocolVersion '
          '— `qa build` then `qa install`';

/// How long the agent waits after an action for the app to stop scheduling
/// frames. A ripple keeps frames coming, so most taps pay the whole cap,
/// while every flow then waits for what it needs explicitly: in a sharded
/// calendar pass a tap measured p50 520 ms at a 500 ms cap and 245 ms at
/// this one (2026-10-23). A route still closing or a scroll still animating
/// is waited out past the cap (the agent's `screenMoving`): without that a
/// short cap left a flow's next target unbuilt.
const int agentSettleCapMs = 150;

/// How long [AgentWindowActions.close] waits for the window to be hidden. The
/// runner gives an app that does not answer four seconds, and leaving full
/// screen first takes under two more.
const int agentWindowHideMs = 8000;

const String driverExtensionMethod = 'ext.flutter.driver';

const List<String> agentTextActions = [
  'done',
  'go',
  'search',
  'send',
  'next',
  'previous',
  'newline',
  'unspecified',
  'none',
];

const Map<String, String> agentKeyAliases = {
  'back': 'back',
  'enter': 'enter',
  'return': 'enter',
  'tab': 'tab',
  'esc': 'escape',
  'escape': 'escape',
  'del': 'backspace',
  'delete': 'backspace',
  'backspace': 'backspace',
  'up': 'arrowUp',
  'down': 'arrowDown',
  'left': 'arrowLeft',
  'right': 'arrowRight',
  'pageup': 'pageUp',
  'pagedown': 'pageDown',
  'space': 'space',
};

/// Every key [AgentWindowActions.key] can press, by the names of the tables in
/// `MainFlutterWindow.swift`: AppKit takes a key by its place on the board,
/// and a name without one has none to send.
const Set<String> agentWindowKeys = {
  'escape', 'enter', 'tab', 'space', 'backspace', //
  'arrowUp', 'arrowDown', 'arrowLeft', 'arrowRight', 'pageUp', 'pageDown',
  'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm', //
  'n', 'o', 'p', 'q', 'r', 's', 't', 'u', 'v', 'w', 'x', 'y', 'z',
  '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '.', //
  '-', '=', '[', ']',
};

/// The name [agentWindowKeys] has for the key a person wrote; [refuse] says
/// that it has none.
String agentWindowKey(
  String name, {
  required Never Function(String message) refuse,
}) {
  final key = agentKeyAliases[name.toLowerCase()] ?? name;
  for (final known in [key, key.toLowerCase()]) {
    if (agentWindowKeys.contains(known)) return known;
  }
  refuse(
    'no key "$name" to press through AppKit; one of '
    '${agentWindowKeys.join(' ')}',
  );
}

const Set<String> androidOnlyKeys = {
  'home',
  'menu',
  'power',
  'app_switch',
  'recents',
};
