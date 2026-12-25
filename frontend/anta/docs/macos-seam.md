# ANTA for macOS — W1, the seam (2026-12-25)

**Status: IN PROGRESS — S0 (`be457151`), S6 (`454c6099`), S7 (`65e51015`), S1 (`fb8d2d8a`), S2 (`28c9679d`) and S8 (`ec973345`) are committed and their reviews answered (`26e69066`, `27a75fc6`, `76f4354f`, `748d8c9b`, `1a21c0c0` with `dbbdab22`); S2 ran green on the macOS build. S3 is committed whole — the seat (`05449a41`, its review's fixes `8befdd45`) and the guard with the quit (`586c1830`) — and so is S9's first run: the levers and a `mac` suite (`20b42aea`, fixes `e059d3c5`) and Control-click (`5b60845c`). At `8befdd45` the suite ran 11 of 11 green on the macOS build, and ⌘Q over a dirty form was walked by hand. The reviews of `586c1830` and `8befdd45` are being answered in two lanes (D22–D25): the guard and the seat in lane A, the quit with its flow in lane B. Next: S4 in lane A, S5 in lane B.** Issue #29, branch `feature/29-macos-seam`. One workstream of the program in `docs/macos-program.md`: that record's §5 is the contract this builds to, and nothing here repeats it.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the gate, §4.2 the window, §4.3 the shell and placement, §4.4 the seat, shown and leaving, §4.5 commands and the menu bar, §4.6 sizes, §4.7 the presenter and the panel, §4.8 menus, dialogs and messages, §4.9 the test and QA levers) · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `flutter-principles` and `anta-context`; `ui-language` for S4 and S6–S8; `verify` and `qa-emulator` for a build or a pass. Switch to `feature/29-macos-seam`.
- A Fable session leads and builds nothing. Each slice of §7 goes to one `implementer` (`effort: medium` for S6 and S7, which are mechanical), is committed when its gate is green, and is then read by one `reviewer` from its commit; the fixes are a commit of their own, and the branch is pushed after each.
- Two lanes (§7), each slice built by its implementer in a worktree of its own, two writers at most. A slice returns as a commit on the worktree's own branch, which is never merged or pushed: the lead takes it as a diff (`git diff --binary <base> <tip> | git apply --3way`) onto the main checkout, runs the whole suite there and commits. Nothing is handed over through the scratchpad: it was emptied once in mid-session, with a slice's patch in it.
- A brief names the slice's part of §4, §5 and its lines of §6, and for anything that builds the Mac app: the QA build only (its database is isolated), and the signing trap — a `codesign` process older than 20 s means a keychain prompt only the owner can answer, so the build is stopped and reported.
- The hot files of the program's §5.7 are this workstream's; after its merge the seam stays their one writer.

## 2. Why

The Mac build is the phone app in a window. One navigator, whose top page is the only page in front; 62 sheets that each build a bottom-sheet route; sizes as `static const`; every page's commands private to its State; nothing between a quit and the unsaved text (program §4.1–7). Every surface needs the same answers to those, so they are built once here and nine workstreams do not each invent them.

## 3. Decisions

The lead's, 2026-12-25, from the program's P9–P19, the survey and a read-only audit of the navigation code that day. The owner overrules any with a word. Append-only.

| | Decision | Why |
| --- | --- | --- |
| D1 | The gate is `MacLayout.active`: one answer per process, resolved in `main()` before `runApp` from `defaultTargetPlatform == TargetPlatform.macOS` and the phone-layout switch. Unresolved it is false, so every existing test is the phone; a test sets it through a test-only setter and resets it. Never `Platform.isMacOS` | `dart:io` follows the host under `FLUTTER_TEST`: on this machine the whole suite would get columns (survey 12: 21, 23) |
| D2 | The shell is the home route, in the root browser's place. It is not a `Scaffold`. `PlatformMenuBar` sits in `MaterialApp.builder`, inside `KeyboardInsetGuard` | Root routes then cover the sidebar with no extra work and `Navigator.of` works in a column. A shell `Scaffold` would take every column's snackbar. The menu bar must be there during onboarding, and its `dispose` clears the whole menu |
| D3 | Placement is a table, not code in each `toX`: `AppNavigator`'s five push helpers ask `AppNavigator.shell?.place(…)`. `shell` is null on the phone, and an absent entry means "push on the root, as today" | The phone's path is untouched, and a surface converts a destination with one entry |
| D4 | While any page route is above the shell, everything pushes on the root | A page pushed from an open dialog, or over a full-window page, would otherwise open behind it |
| D5 | The shell's state is a `ChangeNotifier`, `ShellController`, held statically on `AppNavigator` beside `routeObserver` | `toX` and the restore replay need a synchronous answer without a context; a bloc answers a frame late, and DI would make every existing navigator test register it |
| D6 | An entry covered in its column stays mounted, offstage, its tickers off. A section that is left is disposed once its guard has answered; its scroll and selection return through `PageStorage` and its bloc | The phone keeps covered pages alive and pages rely on it. Keeping left sections alive too (two calendars, an editor) is a cost nothing has asked for yet (§9) |
| D7 | `RouteAware` stays the callback a page implements. A page subscribes through `AppNavigator.listen` / `unlisten` and reads where it sits from `PageSeat.of(context)` | Sixteen pages' logic already lives in `didPushNext` / `didPopNext`; on the phone `listen` is `routeObserver.subscribe`, with the same timing |
| D8 | "Shown" means: top of its column, its section selected, no page route over the shell, the Settings panel closed. A sheet, a dialog, a menu and a form panel do not hide a page; the Settings panel does | The phone's observer fires only between page routes, and settings are page routes there: pages save on leaving for them and re-read on return. So "settings changed" needs no third event |
| D9 | Two contracts for unsaved work. The **guard** (`PageSeat.guard`) asks "may I dispose you?" before an entry is replaced, its section changes or it goes back; it may refuse, and the selection then stays where it was. The **registry** (`UnsavedWorkRegistry`, from M0) says "write what you hold": a hidden window and a quit call `flushAll()` and never ask | `dispose` writes nothing, so a missed ask is a loss; and a refusal must not be able to keep a window from hiding |
| D10 | ⌘Q with a dirty guarded form open is held: the form's own discard question is asked, and "keep editing" cancels the quit. `FormSheetFrame` registers this for every guarded form | A half-made form cannot be written, so this is how program §5.1's "a form's draft" is kept. It is the phone's rule (leaving a dirty form asks first) and what a Mac app does |
| D11 | Sizes: a constant whose Mac value differs becomes a static getter on its metric class, answering from the set `MacLayout` picked; one that is equal stays `const`; an expression that read a getter loses its `const` | Some 2,000 call sites keep their names, and only the `const` contexts of the constants that differ change (survey 2: §3). A lookup through `context` would not reach static helpers and default parameters |
| D12 | Sheets: one presenter, `showFormSheet`, with a kind per existing flag pattern. On the phone it calls `showModalBottomSheet` with that kind's flags, unchanged; on the Mac every kind is a panel on the root navigator. All 62 calls move in this workstream; a popover comes later, with the surface that needs one | "A first build may ship every sheet as a panel" (program §5.2); the anchor a popover needs is known only to its caller |
| D13 | Commands: a page publishes bindings (id → enabled, checked, invoke) to one registry while it is shown. The menu bar is a fixed model of ids, titles and shortcuts, built in Dart; a toolbar button and a context-menu row invoke the same binding; an item with no binding is disabled | Program §5.5: the handlers are private to each State today, and `PlatformMenuBar` replaces the native menu whole |
| D14 | The title bar (P13) is proven by numbers: a probe in debug and QA builds returns the window buttons' frames and what `hitTest` answers at a point. The lead takes P13's fallback — the standard title bar above the toolbars — if the toolbar's zone cannot take both clicks and drags | A screenshot of the real window needs a permission prompt, and the QA agent's own shot stops at the Flutter view |
| D15 | The phone-layout switch is the environment variable `ANTA_PHONE_LAYOUT=1`, read once at start-up by `MacLayout` and, from S1, by the window's Swift; `qa run` and `qa relaunch` take `--[no-]phone-layout`, and a pass inherits the variable from its shell (S0) | §4.1 had left the mechanism open. A launch argument reaches Dart only through a `main` with a parameter, and a test pins the text `void main() async {` (`shared_refresh_wiring_test.dart:528`); the variable needs no change to `main` and Swift reads it before the window shows. S1's build proves that it reaches the signed, sandboxed app |
| D16 | The presenter bounds a sheet's height on the phone as well as on the Mac (S7; §4.7 had given it the height on the Mac only): a builder returns its content and never the box around it | A builder would otherwise have to know which route holds it, and each of the 62 calls would keep a branch by layout |
| D17 | The title-bar zone is one `MacTitleBarArea` over the whole app, and the gesture arena decides what it takes: a mouse press in the toolbar's height that no control wants, at once on empty ground and, for a press that slips off a button or a dialog's barrier, as soon as that gives up its tap. No toolbar wraps itself (S1's review; replaces a wrapper per toolbar that looked for a `Listener` under the pointer) | A screen with no toolbar and any screen under a barrier could not be dragged at all, and a `Listener` is the wrong test both ways: a slider is none, a tooltip has one. A second area inside the first leaves neither alone in the arena, so neither drags |
| D18 | A window closed in full screen leaves it first and comes back windowed: the one exception to "as it was" (§4.2) | Ordering a full-screen window out leaves its Space empty, and re-entering on a Dock click would animate a Space switch nobody asked for |
| D19 | On the Mac, Enter answers a dialog with its safe button: it cancels a `confirm`, and no caller can turn that round; it keeps editing on the discard question, and takes the primary of a prompt and of a chooser with a choice already made; a one-button `action` takes no key | `isDestructive` only ever chose a colour: of the 15 confirms without it, 13 lose data, a setting or a connection, and four `action` dialogs quit the app and appear by themselves when a job ends (review of `ec973345`). An opt-in for a harmless confirm was built and taken out again: a key held in the system's file panel reaches the dialog that follows it as a fresh press (second read, `1a21c0c0`) |
| D20 | A message sits centred at the bottom of what raised it — the content area for a seated page, the window for a page or a panel over it — whichever road carries it, and its width is read in `build`. Built with the columns (S4) | As S8 built it, the calendar's messages and the notes' sit 120 px apart, the width is fixed when the bar is raised (the baked geometry the snackbar rule forbids), and a list column is narrower than the bar |
| D21 | Control-click is a secondary click, translated once in the window. Built after S9's levers, which prove it on the build | The framework's gestures never read the Control key (checked in the SDK), so the press arrives as a primary one; one place serves rows, text fields and every later surface |
| D22 | A page that takes itself away takes itself alone: a route is popped when it is the current one with nothing of its own to close, else removed from beneath, and a column's entry leaves whatever is over the window. What lies over the page stays and is its opener's to close. Replaces the rule of the seat's first review, which popped everything above the page | That rule's raw pops took a guarded, dirty form unasked and another's notice unread (review of `8befdd45`). It is what the app's two self-leaving pages do today, so a surface that moves onto `seat.leave()` changes nothing on the phone |
| D23 | A guard is `isClean` beside `ask`. A page is asked only while it is not clean, and its yes means clean until it takes new input, so it may stay after a yes with its guard standing. The shell reads every page again after each answer and moves in the same turn as a check that finds all of them clean. A pick that had to wait is dropped when something has opened over the shell meanwhile | With a remembered yes, text typed into one page while another's question was pending was disposed unasked, and a page that dropped its draft on yes could stay on unguarded (review of `586c1830`). Clean pages move in the same call, which is every move today |
| D24 | A seated page is told `didPushNext` / `didPopNext` when a page on the home route would be on the phone — a page route pushed directly on it — and by what happens in its column; a cover that nothing explains any more ends. `isShown` keeps D8. Narrows the seat's first review, which told the pages at every push and pop | D7's "the same timing": a page pushed from a sheet tells a phone page nothing, and `calendar_page` moves its day on `didPopNext`, which would then happen under its own open sheet (review of `8befdd45`) |
| D25 | While Dart answers an exit request — the question and the flush — the window cancels every further one and comes forward. An exit the app itself forces (after a database switch, a restore, a sync bind) passes the question | The engine answers a second `terminate:` with "now" for as long as the first is unanswered (`FlutterEngine.mm:237`, `FlutterAppDelegate.mm:79`): a second ⌘Q under the question ended the app with its draft, unflushed. And a refused forced exit is a dead button over a database already closed |

## 4. The spec

A name here is the name to build; a signature may grow, and a change to one is reported, since surfaces build to them.

### 4.1 The gate

`MacLayout` in `lib/core/`: `static bool get active`; `static void resolve({required bool phoneLayout})`, called once in `main()`; a `@visibleForTesting` setter that takes `null` to reset. The phone-layout switch is read at start-up and set without a rebuild, by whatever the QA harness can pass to the Mac app (a launch argument, or a QA override that takes a relaunch); `qa` gets a way to set it. A test helper in `test/support/` sets the macOS platform override, `MacLayout`, and a 1280 × 800 surface, and resets all three (built as `useMacLayout(tester)`, which resets through `addTearDown`, so a `dispose` at the end of a test still sees the Mac; `MacLayoutVariant` runs the same code for a suite that wants a variant, and neither puts back a platform override it found; the switch's mechanism is D15). The answer is one per isolate, not per process: in a worker (`Isolate.run`) the gate is unresolved and reads false, so nothing that runs there reads the gate or a size that follows it (none does at `454c6099`). Nothing that differs by layout may be cached once per process: `AppTheme`'s `_light` and `_dark` were built once (survey 12: 6) and are now kept by brightness, platform and layout.

### 4.2 The window

In `macos/Runner`. Content 1280 × 800 at the first launch, at least 700 × 480, the frame remembered. A full-size content view under a transparent title bar with no title; the three buttons centred on the 52 pt toolbar line at the sidebar's leading edge; the window drags by a toolbar's empty area and zooms on a double click there, and a Flutter control in that zone takes its click. Closing hides (P12): the close button flushes (`flushAll()`), then orders the window out; the app no longer ends with its last window; a Dock click and Window ▸ ANTA show it again as it was; ⌘Q quits through the exit handler of M0. One method channel carries `show`, the leading inset the buttons need (0 in full screen) with its changes, and — in debug and QA builds only — the probe of D14. With the phone-layout switch on, the window is today's: the standard title bar at 800 × 600.

As built (`fb8d2d8a`, `76f4354f`). A native view that refuses the drag covers the title bar, so the window server moves nothing by itself: Dart asks for the drag (`MacWindow.titleBarPressed`, D17), and Swift drags only while the button is still down, zooms or minimises by the system's double-click setting, and does neither in full screen. P13 holds with an empty unified `NSToolbar` on macOS 27.3; older systems are unchecked. `main()` awaits `MacWindow.attach` before `runApp`, so the first frame knows the inset (79; 0 in full screen). A close before Dart's first call hides at once; after it Swift waits 4 s for the flush's answer and hides anyway; a Dock click calls off a hide on its way. The probe: the buttons are 14 × 14 at x 19, 42 and 65, centred on y 26. By hand, in no test: a drag with a real mouse from empty ground, from a button and from a barrier.

### 4.3 The shell and placement

```dart
enum PagePlace { root, section, sectionList, detail, deeper }
enum ShellColumn { list, detail }
enum UnstampedPage { newNote, search, reportDetail, check, guideTopic, shortcutEditor, vocabularyEditor }
typedef PlaceRule = PagePlace Function(ShellColumn? from);   // null: asked from no column
const Map<Enum, PlaceRule> shellPlaces = {};                 // NavDestinationKind or UnstampedPage; absent = root

class ShellController extends ChangeNotifier {
  NavDestination? get section;                 // null = Root, the phone's "at home"
  List<ColumnEntry> stackOf(ShellColumn column);   // bottom first
  List<NavDestination?> get path;              // what the history records beneath the root's routes
  int get revision;                            // moves on every change
  Future<T?>? place<T>(BuildContext? from, Widget page, NavDestination? to, UnstampedPage? kind);
  Future<bool> leaveTop(ShellColumn column, [Object? result]);
}
```

- **Places.** `section` selects a sidebar row and gives its page the whole content area; `sectionList` selects it and seats its page in the list column, the detail beside it empty (the plain ground) until something fills it; `detail` replaces what the detail column shows; `deeper` goes one level down in the asking column. `root` pushes a route, as on the phone.
- The future `place` returns completes when its entry leaves the column, with null when it was replaced: callers await a push today (§6).
- **Layout.** `sidebar | list 300 | detail` or `sidebar | content`, program §5.1's numbers as constants of a `ShellMetrics` class. Each column gives its child a `MediaQuery` with the column's own size. Under about 1000 the sidebar folds away, and ⌃⌘S or its button brings it over the content; while it is away the leading column's bar keeps clear of the window's buttons.
- **Sidebar.** Its rows are data shared with the drawer (`app_drawer.dart`): the labels Calendar, Notes, Folders; P1's ten rows; "Root" at the head of Folders, which is `section == null` and shows the root browser; the sync status last. Selection in `secondaryContainer`. Ids `sidebar-*`. W2 adds the folder tree under Root.
- **History and restore.** The history observer takes the shell's `path` as the base of what it records, format v1 unchanged; the replay goes through `place(from: null)`; the restore fingerprint includes `revision`; the seal is untouched.
- **A phone bar in a column.** `unified_app_bars.dart` and `folder_sliver_app_bar.dart` draw no menu button in a column seat and a back chevron only when the entry is deeper (ids `shell-list-back`, `shell-detail-back`).

**As built (`28c9679d`, `748d8c9b`).** One content column: a section's page sits in `ShellColumn.detail` and the other four places answer null, so their pages still open over the window. What the sketch above does not say: a section left is disposed at once and reopens at its top — nothing in `lib/` keeps a scroll position, so D6's "keeps its place" waits for §9's kept sections; `place` answers null while anything is over the shell (D4) and does nothing for the row already selected, while `revision` moves on every pick, because the replay reads it; Root is `showRoot()`, having no destination; the navigator finds the live page of a kind through `_shows`, by which the home route counts as its section, so a `toX` to the section in front reaches its notifier; `toCalendarOccurrence` from Overview, Report or Checks selects the Calendar section; `detach` goes by the mounted shell and not by its route, since a remount attaches before the old one is disposed. The shell's `PopScope(canPop: false)` is load-bearing: a back that passes the home route is `terminate:` on macOS. On the build (`28c9679d`): every row opens its page, a panel covers the sidebar, a pushed page returns to its section, and a section survives a relaunch.

### 4.4 The seat, shown and leaving

```dart
abstract interface class PageSeat {            // RouteSeat on the phone, ColumnSeat in a column
  static PageSeat? of(BuildContext context);   // no inherited dependency
  bool get isShown;                            // D8
  bool get isFrontmost;                        // shown, and no popup route above
  void leave([Object? result]);                // this page, wherever it sits
  VoidCallback guard(LeaveAsk ask);            // a no-op on the phone; returns its unregister
}
enum LeaveReason { replaced, section, back }
typedef LeaveAsk = Future<bool> Function(LeaveReason reason);   // true: written, may be disposed

// on AppNavigator
static void listen(RouteAware page, BuildContext context);
static void unlisten(RouteAware page);
```

- In a column the shell calls `didPushNext` on the outgoing entry synchronously, before it notifies; `didPopNext` on the one uncovered; `didPop` on one that leaves. A page built already covered reads `isShown`.
- `AppNavigator.pop` / `maybePop` from a column seat, with nothing local to close, is `seat.leave()`. The shell never calls `maybePop` on the home route — every column's `PopScope` hangs on it — and a debug assert refuses to pop home.
- Asks are serialised: one in flight, the newest target wins, the selected row moves after the answer, no timeout (a slow write must not become a lost one).
- `isTopPage`, `_isOnTop` and the `servesX` checks answer through the seat.

**As built (`05449a41`, `586c1830`, `8befdd45`; D22–D25 change it once more).** `PageSeat` and `RouteSeat` are in `lib/services/page_seat.dart`, `ColumnSeat` and `ShellSeat` beside the controller. `PageSeat.of` walks for its answer and is null in a `State`'s `dispose`; a route's seat is found among the routes the observer keeps mounted, each let go when its `completed` does. The nine direct subscribers and `RouteSubscription` listen through `AppNavigator.listen`. The home is a `ShellHomeRoute`, whose `didPop` refuses in release too: `main.dart` builds it through `onGenerateRoute` on the Mac and keeps `home:` on the phone. So a `popUntil` whose predicate misses would loop there, and `removeRoute` is not refused. Guards live on the `ColumnEntry`, and a move is carried out at once when nobody guards what it disposes. The quit asks through `QuitGuard` (`lib/services/quit_guard.dart`, outside GetIt like `MacWindow`), where `FormSheetFrame` registers every guarded form and the vocabulary editor itself; anything lying over a dirty form refuses the quit. The window's hide is `AppLifecycleState.hidden`, which the engine sends for ⌘H, a minimise and a full cover, while `inactive` is a mere ⌘Tab. On the build at `8befdd45`: ⌘Q over a dirty form asks and keeps the form, Discard exits, a closed window comes back for the question, a clean form quits.

### 4.5 Commands and the menu bar

A registry service, `AppCommands`: a page publishes a map of `AppCommandId` → binding while it is shown and withdraws it when hidden; listenable. The menu model is program §5.5's eight menus, the mock's fourth board item for item, with P16's shortcuts; titles in en / de / ro. Edit's Undo, Redo, Cut, Copy, Paste and Select All go to a published binding when there is one, else to the focused field through Flutter's own text intents. View ▸ Zoom scales text through `MediaQuery.textScaler`, beside `QaTextScale`. ANTA ▸ Settings… (⌘,), Help ▸ How to use ANTA and About open today's pages until W9 moves them. Window ▸ ANTA shows the window.

The model, from the mock's fourth board (`MenuBar.dc.html`, transcribed 2026-12-25); `|` is a separator, `▸` a submenu whose items its page publishes:

- **ANTA**: About ANTA | Settings… ⌘, | Hide ANTA ⌘H · Hide Others ⌥⌘H | Quit ANTA ⌘Q
- **File**: New Note ⌘N · New Folder ⇧⌘N · New Event ⌥⌘N · New Event from Template ▸ | Close Window ⌘W · Save ⌘S | Import… · Send a Copy… · Export Events (.ics)…
- **Edit**: Undo ⌘Z · Redo ⇧⌘Z | Cut ⌘X · Copy ⌘C · Paste ⌘V · Select All ⌘A | Search All Notes… ⌥⌘F · Find in Note… ⌘F · Find & Replace… · Find Next ⌘G · Find Previous ⇧⌘G
- **Format**: Bold ⌘B · Italic ⌘I | Checkbox ⇧⌘L · Bulleted List ⇧⌘7 · Numbered List ⇧⌘9 | Your Shortcuts ▸
- **View**: Hide Sidebar ⌃⌘S · Hide Day Column ⌥⌘I | Month ⌘1 · 2 Weeks ⌘2 · Week ⌘3 | Preview Note ⇧⌘P | Zoom In ⌘+ · Zoom Out ⌘− · Actual Size ⌘0 | Enter Full Screen ⌃⌘F
- **Go**: Back ⌘[ · Forward ⌘] | Today ⌘T · Previous ⌘← · Next ⌘→ · Go to Date… ⇧⌘T | Calendar · Overview · Report · Checks · Categories · Alerts | All Notes · Recent · Counters · Charts
- **Window**: Minimize ⌘M · Zoom | ANTA | Bring All to Front
- **Help**: How to use ANTA

The board draws no item disabled or checked, so these are the lead's: the system's own items (Hide, Hide Others, Quit, Minimize, Zoom, Bring All to Front, Enter Full Screen) are `PlatformProvidedMenuItem`s; Close Window goes to the window's hide path and never to `performClose:`, which beeps when `windowShouldClose` answers no; Hide Sidebar and Hide Day Column name what they will do, and the grid's format in use carries the check.

### 4.6 Sizes

The mechanism is D11. The Mac set is `docs/macos-seam-sizes.md`, a `designer`'s spec from the approved mock: its §1 is every constant that takes a Mac value (program §5.3's roles and what must follow them), §2 the sums that prove the roles, §3 the new `ShellMetrics` and three new `FormMetrics` getters, §7 the call sites that need more than a number — literal line heights, the switch and the checkbox's boxes, the sheet header's ✕ — each fixed so that the phone does not change. Its lettered defaults A–S stand as the lead's. `FormMetrics.rowMinHeight`, `glyphSize` and `subRowInset` take their own Mac values and stop following `RowMetrics`. Floors: no text under 10 pt, no pointer target under 28. Nothing was rendered for that spec, so S10's design review measures the heights at both sets.

### 4.7 The presenter and the panel

`showFormSheet<T>(context, {required FormSheetKind kind, required WidgetBuilder builder})` in `lib/widgets/`. The kinds are today's flag patterns (survey 2: §1): the common one (43 calls), the guarded form (7), the guarded content-tall form (2), and each older chrome as it is (10 calls) — every kind reproducing its flags exactly on the phone.

On the Mac every kind is a panel route on the root navigator: 480 wide, radius 16 on all four corners, 56 from the window's top, at most the window less 80 tall, the body scrolling, the window dimmed behind it. No drag, no pill and no handle strip (`SheetHeader`). Esc leaves through the guard. ⌘↩ invokes the frame's primary action, which the frame now knows: `FormSheetFrame` takes the action its header's Save calls. The height each builder wrote (`sheetHeightFactor`, the clamps) is the presenter's on the Mac, and a `DraggableScrollableSheet` body gets a fixed box.

As built (`65e51015`, `27a75fc6`). The kinds are `subSheet`, `filler`, `form`, `contentForm` and four `older*` ones that keep a chrome from before the UI language flag for flag; nothing new takes one. The height is the presenter's on the phone too (D16), and a test refuses `showModalBottomSheet` in any other file. Every panel is on `pageGround`, and `filler` and `form` always fill it, or their body would resize it. `FormSheetFrame.primaryAction` is a getter read at the keystroke, because Save follows controllers without rebuilding the frame; ⌘↩, the numpad's Enter included, reaches it through an early key handler on the front route only, and the editor fork answers `cancelOperation:`, so Esc in a description leaves through the guard. A draggable body is `FormSheetDraggableBody`. The ids are `mac-panel` and `mac-panel-barrier`. By hand, in no test: ⌘↩ while an input method is composing.

### 4.8 Menus, dialogs and messages

Menu rows at the Mac's height, `formMenuHeight` following. `showFormMenu` also opens from a point, for a right-click, and a list of `RowAction` opens as a context menu of plain items. A chooser dialog's width is capped, a message's text wraps at a maximum width, and the default button takes Enter. A snackbar has a maximum width and sits centred. A flat row's selection is rounded, in `secondaryContainer` (`ContentRowShell`).

**As built (`ec973345`, `1a21c0c0`, `dbbdab22`).** `showFormMenu(at:)` opens a menu at a global point through a route of its own, placed by its measured size: a corner at the pointer, flipped per axis, pinned to the window's edge where it fits on neither side, and then `ShellMetrics.menuPointerGap` beside the pointer so that no row lies under it. `showRowActions` is the one entry for a row's actions — the sheet on the phone, the menu at the pointer on the Mac — and `ContentRowShell.onSecondaryClick` reports the click; no page is wired to it yet. In the Mac's menu an action that is off is absent, where the sheet dims it. A dialog is at most 400 wide through `AppTheme.dialogTheme`, which also reaches the dialogs `AppDialogs` does not build; Enter follows D19. A snackbar is at most 480 wide, by the theme on the Scaffold's road and by the body on the overlay's; D20 replaces how that width is found.

### 4.9 The test and QA levers

- **Goldens.** `macGoldenCells`, apart from `goldenCells`: 1280 × 800 light en, 1280 × 800 dark de, 700 × 480 light ro; a platform on `GoldenCell`; `goldenShellApp`; the system font's stand-in registered under the Mac family's name; a tolerance in pixels for a wide cell; one golden of the shell.
- **QA.** A pointer kind on tap and drag; `hover`, a secondary click, a double click, a modified click, a wheel scroll, the window's size, the layout switch; `back` through the shell; a `platform` key in a suite's manifest; a `mac` suite with its prelude — every sidebar row opens, a sheet covers the sidebar, text typed before a quit is there after.

**As built (`20b42aea`, `e059d3c5`, `5b60845c`).** On macOS the harness reseeds through the running agent, the sandbox refusing a write from outside the container. The verbs: `click` (`--secondary`, `--double`, `--mod`), `hover`, `wheel`, `window` (`show`, `close`, `size`, `key`, `click`) and `errors --strict`; `window key` and `window click` go through AppKit, the others through Flutter. A suite's manifest takes `layout=mac|phone` and `platform=…`, and a flow that cannot run on a platform is recorded as not here, never as green. The `mac` suite has eleven flows, and its lint demands `errors --strict` at the end of each and before every relaunch and quit. Control-click is translated in `MainFlutterWindow.sendEvent`, at the left mouse down, for the press, its drags and its up. Not proven: a real mouse or trackpad, a translated drag, a 1x display.

## 5. Behaviour

**Must not change** (with program §5.6):

- With `MacLayout.active` false nothing differs: every route, flag, size, string and id. The whole suite and the 119 goldens pass unchanged; a test changes only where it read, in a `const` context, a constant that is now a getter.
- `last_location_stack` v1, the restore seal, and `_resolveChain`'s checks on deleted targets.
- Each sheet's flags on the phone (drag, safe area, height, shape, ground), every guard and its question.
- `SemanticsIds`: additions only, in the blocks `shell-*`, `sidebar-*`, `menu-*`, `mac-panel*` (`panel-*` was taken: the calendar's `panel-mode-*`).
- The pin of `test/widgets/keyboard_inset_wiring_test.dart`: `builder:` begins with `KeyboardInsetGuard(`.
- No table, no setting the phone must understand, no package (`pubspec.yaml` untouched), the sandbox and the bundle id as they are.

**Deliberately changes**, on the Mac build only: the window's size and title bar; closing hides; the home is the shell; sheets are panels; the Mac's set of sizes; a menu bar built in Dart.

## 6. Facts from the tree

At `645ed7b0`; re-grep before editing.

- Push helpers: `lib/services/app_navigator.dart:106, 120, 137, 169, 181`. Pushes outside them: `:766` (`toCalendarOccurrence`) and `lib/pages/sync_settings_page.dart:2094`. Helpers called from outside the navigator: `lib/main.dart:583`, `vocabularies_page.dart:95, 104`, `calendar_guide_page.dart:34`, `calendar_guide_try_alerts.dart:211`.
- Unstamped pages: `app_navigator.dart:431, 481, 932, 948, 1004, 1046, 1604`.
- Callers that await a push: `optimized_folder_content_page.dart:3268`, `calendar_checks_page.dart:435`, `calendar_page/actions.dart:198`. A page pushed from inside a dialog: `optimized_note_editor_page/toolbar.dart:83–87` (D4).
- Home: `lib/main.dart:925–935` (`_buildHome`); the observers `:883–887`. Replay: `app_navigator.dart:1699–1706`, `_resolveChain` `:1726`, the fingerprint `:1715`. Recording: `navigation_history_service.dart:186–194` (`_publish`, from index 1), the seal `:67–73`.
- Direct `RouteAware` subscribers, one line each: the editor, the browser, `all_notes_page`, `guide_book_page`, `counter_management_page`, `search_page`, `calendar_page`, `calendar_settings_page`, `calendar_overview_page`; six more go through `RouteSubscription` (survey 1: 14). `alarm_page` stays a route.
- Left to their surfaces — raw self-pops: `optimized_note_editor_page/remote.dart:485`, `calendar_check_detail_page.dart:227`, `sharing_page.dart:583, 1037`, `vocabulary_editor_page.dart:556`; reads of `isFirst`: `chart_page.dart:302`, `optimized_folder_content_page.dart:518`.
- Leading buttons: `unified_app_bars.dart:167–175, 483–493`, `folder_sliver_app_bar.dart:225–255`, `leading_nav_pair.dart:73, 89`. Also `share_notice_listener.dart:431` (`_pageInFront`) and `test_driver/qa_agent.dart:1131–1135` (`back`).
- The window: `macos/Runner/Base.lproj/MainMenu.xib:333–338`, `MainFlutterWindow.swift`, `AppDelegate.swift:6`.
- The 62 sheet calls by pattern, the frame and the metrics: survey area 2, §1–3. The levers: survey area 12.
- From the presenter (`27a75fc6`), for the surfaces. Two sheets still bound their own height: `note_match_list_sheet.dart:144` (0.6 of the window) and `content_rows.dart:331` (0.92; the panel's cap wins). The ten `older*` calls: `optimized_folder_content_page.dart:1904, 1952, 2035`, `money_detail_sheet.dart:35`, `pairing_sheet.dart:29`, `content_rows.dart:322`, `note_match_list_sheet.dart:42`, `label_swatch_strip.dart:28`, `move_history_sheet.dart:16`, `bar_switcher_sheet.dart:38`. `sync_space_picker_sheet.dart:118` has no Save, so ⌘↩ does nothing there. A panel sits on the root navigator and takes the opener's themes only: a provider placed inside a column is out of its reach. `MediaQuery.size` in a panel is the window's, so a body sizes from its constraints. In a test the binding sends `cancelOperation:` itself after an unhandled Esc; sent by hand as well, it dismisses twice.
- From the window (`fb8d2d8a`, `76f4354f`), for S5 and S9. No code builds Window ▸ ANTA yet, so until S5 the Dock is the only way back to a closed window. For S9: `qa run --fresh` and `--seed` fail on macOS with EPERM on the app's container, so a reseed there goes through the agent; `qa shot -d macos` fails ("RenderBox was not laid out"); a window covered by others reports `lifecycle=hidden` and stops drawing, so a flow sends the `window` op's `show` first. Pinned as source text only, and waiting for the `mac` suite: a hide called off by the Dock, a failed exit from full screen, a close before Dart attaches, the hide after the flush's answer, the inset in and out of full screen, the double-click setting.
- From the shell (`28c9679d`, `748d8c9b`), for S4, S9 and the surfaces. All notes and Recent draw a back chevron that does nothing (`all_notes_page.dart:382`, `FolderSliverAppBar(isRootPage: false)`), every section still draws its menu button, and Root lists "All notes" and "Recent" beside the sidebar's own rows: S4's bar in a column, then W2. A stack recorded before the shell existed replays as routes over it, which is v1 read as written. The sidebar's sync row learns that a quota pause ended only on resume, at the day's change or with a new status (W10). The agent's `back` has no flow (S9).
- From menus and dialogs (`ec973345`, `1a21c0c0`), for the surfaces. The Mac's context menu shows labels only, so what the sheet's header carries has no counterpart: the colour-label strip (`folder_row.dart:305`, `note_row.dart:359`), the partner's "only X can change this" line and the shared-folder tick (`folder_row.dart:349`) — W2 gives the menu a Label action and decides the rest. `ContentRowShell` does not apply `listRowInset` (W2). The phone's action sheet runs the chosen action without asking whether its row is still mounted; the Mac's menu asks, and drops the action when it is not — a lazy list unmounts a row that is only pushed out of its built range, so a page hands `showRowActions` its own context (W2). Dialogs not built by `AppDialogs` take no Enter: `counter_form_dialog.dart:51`, `event_editor_sheet/saving.dart:284`, `permission_prompt_dialog.dart:38`, `markdown_settings_page.dart:552` and the folder, note, counter and icon pickers. Two raw `SnackBar`s pass `CustomSnackbar` by: `shared_note_copy.dart:52`, `share_list_frame.dart:61` (W10, with D20). Not seen in real fonts or heard in VoiceOver: S10.
- From the gate's review (`be457151`), for S9. `qa launch` and a pass's reseeds take no layout flag and inherit the shell's variable, and `MacosDevice.bringToFront` goes through `open`, which never carries it: a pass reads the layout in force from the agent's info and stops on the wrong one.
- From M0's alerts fix (`f8a7a176`), for S9. Three saved flows pass only where alerts ring, so they take the manifest's platform key: `calendar/11_tier1_sheets.txt:58` and `calendar/14_quick_alarm.txt` wait for `quick-alarm-row`, and `alerts/00_test_alarm.txt` needs a ring.
- From M0's quit flush (`40557f09`), for S3. The registry asks editors only: a guarded form's draft and the editor's `_keptDeletedNotesText` are not written at a quit, and a write that fails there is only logged. A `flushToStorage` that stalls leaves the editor's `_pauses` above 0 after the registry's 3 s: nothing at a quit, but once the window only hides, every later debounced write counts as leaving and passes a failed conflict copy's hold (`optimized_note_editor_page/remote.dart:122`).
- From the seat and the guard (`05449a41`, `586c1830`, `8befdd45`), for S4 and the surfaces. Before a page is seated: `sharing_page.dart:1039` and `calendar_check_detail_page.dart:229` remove their own route when it is not current, and seated that route is the home (they move to `seat.leave()` first); `share_notice_listener.dart:432` (`_pageInFront`) answers the home's context, so a notice over a section takes the wrong message road (D20); `slider_setting_row.dart:108` takes an active route for "the page is still there" (W9); `chart_page.dart:259, 297` ask `isTopPageRoute` of the home, which is true for any seated page (W8); a bar that lets `AppBar` imply its back arrow still pops raw (`calendar_guide_bar.dart:105`, the overview page; S4). For W3: the editor's `_keptDeletedNotesText` is not written at a quit and should register with `QuitGuard`. For W4: the Calendar section overflows by 35 px at 700 × 480, by reading at `calendar_bottom_panel.dart:374` inside `calendar_page.dart:595`, and the `mac` suite's `07_sidebar_small` leaves that row out until then. No test mounts onboarding giving way to the shell inside `ShellHomeRoute`: `main.dart` is pinned as text.
- From the levers (`20b42aea`, `e059d3c5`), for S9's second run and the surfaces. A secondary, a double and a modified click have nothing to answer them until W2's context menu, and Go ▸ Forward has nothing behind it. No flow yet for the Dock's reopen, a close in full screen and the double-click setting. `doctor` cannot read pending markers on macOS. The phone's saved suites run on the Mac for information only: `browser/02_reorder` drags by a phone's points, and six calendar flows are red there.

## 7. Slices

| | Lane | Builds | Besides the gate |
| --- | --- | --- | --- |
| S0 | A | The gate, its test helper and the `qa` switch (§4.1) | — |
| S1 | A | The window (§4.2) | The probe's numbers from a QA build; the switch still opens today's window |
| S2 | A | The shell with one content column: the controller, the sidebar's rows as sections, `place` in the helpers, recording and replay, the seat-aware `pop` with its assert (§4.3) | On a build: a row selects and never stacks, a sheet covers the sidebar, a section survives a relaunch |
| S3 | A | In two runs. The seat, `listen` / `unlisten` in the nine direct subscribers and `RouteSubscription`, no raw back on the home route; then the guard, D10's question, the flush on hide (§4.4) | — |
| S4 | A | Two columns and `deeper`, the column's `MediaQuery`, a phone bar in a column, the folding sidebar (§4.3), where a message sits (D20) | — |
| S5 | A | Commands and the menu bar (§4.5) | On a build: every menu item's state |
| S6 | B | The size mechanism and the Mac set (§4.6) | — |
| S7 | B | The presenter, the panel and the 62 calls (§4.7) | — |
| S8 | B | Menus, dialogs and messages (§4.8) | — |
| S9 | B, then A | In two runs. The harness's levers and a first `mac` suite, then Control-click (D21); after S5, the suite whole and the Mac's goldens (§4.9) | The suite green on the macOS build |
| S10 | A | The close: the phone's saved suites on the emulator, the design review of the primitives at the Mac's sizes, the references (`ui-language`, `anta-context`, `qa-emulator`, `flutter-principles`), the pull request | — |

Lane B owns `lib/constants/` (the metric classes and `app_theme.dart`), `form_sheet_frame.dart`, `form_rows/sheet_header.dart`, the presenter, `form_menu_item.dart`, `content_rows.dart`, `app_dialogs.dart`, `overlay_snackbar.dart` and `lib/utils/custom_snackbar.dart`; in any other file it changes only the line a `const` or a sheet call sits on. Lane A owns the rest of §6. Lane B starts after S0.

## 8. Definition of done

1. With `MacLayout.active` false: the suite green, the goldens unchanged, the phone's saved suites green on the emulator.
2. On the macOS QA build at 1280 × 800 and at 700 × 480, light and dark, en / de / ro: every sidebar row opens its page and a second click on it does nothing; a sheet opens as a panel over the dimmed window, Esc and ⌘↩ work, a dirty form asks; closing hides the window and the Dock brings it back as it was; ⌘Q writes what is unsaved and asks with a dirty form open; the section is there again at the next launch.
3. The probe: the window buttons' centre sits on the toolbar's line; a click at a toolbar button's centre reaches Flutter; the toolbar's empty area drags.
4. The menu bar shows the eight menus in three languages; an item with no binding is disabled; Edit's items work in a plain text field.
5. No `showModalBottomSheet` call is left outside the presenter (grep), and no primitive holds a literal of §5.3's phone values.
6. The `mac` suite is green and `qa errors` is clean.
7. `ui-language` and `anta-context` say how a surface uses the seam: a place entry, `listen`, a guard, a binding, `showFormSheet`.

## 9. Deferred

- **Popovers** — an anchor on `showFormSheet`: when the first surface needs one (W5), through the hot-file route.
- **Left sections kept alive** (D6): if a surface shows state that `PageStorage` and its bloc cannot bring back. P19's "returns to the page as it was left" is the test.
- **The developer-mode unlock** (five taps on the drawer's header) needs a home on the Mac: W9, with About.
- **`SystemNavigator.pop()` after a database switch, a restore or "Delete all data"** (`database_settings_page.dart:836, 939, 1295`): W10 checks what the flush then writes on the Mac. By reading, the location service — emptied by the switch, still recording — can write an empty location into the database now active, and an editor still mounted its position; the phone's pause does the same.
- **Two FABs' hero tags in two columns** (`counter_management_page.dart:65`, `calendar_add_fab.dart:287`): their surfaces, where the FAB goes anyway.
- **A chart stops whenever another app has focus** (`chart_page.dart:219`): W8.
- **A write that fails at a quit is only logged**: `flushAll` would have to return its failures and the quit ask "not saved — quit anyway?", which is a new string and the owner's decision.
