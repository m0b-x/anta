# Verbs in full

Reference, not rules — moved verbatim from the qa-emulator SKILL.md on 2026-10-11. Read only the part the task needs.

Contents: Verbs (every verb's flags, an example and its real output) · The Mac's verbs · Reading `doctor` · Targets · Reading a dump · Reading a screenshot.

Two moved lines point outside this file: the `devices` row's "see above" is the `qa devices` output, now in `harness-notes.md`; the `AutomationId` link was written from SKILL.md's folder — the file is `lib/widgets/automation_id.dart`.

## Verbs

Every acting verb also takes `--wait T` / `--wait-gone T` / `--wait-timeout S`
/ `--settle MS` / `--shot NAME` / `--dump`. A `--settle` beside a wait pauses once
what was waited for is there (until 2026-12-27 it was dropped without a word).

| Verb | Example | Real output (2026-09-16) |
| --- | --- | --- |
| `devices [--all]` | `qa devices` | see above |
| `state [--json]` | `qa state` | `device=B57A8680-… (ios)  app=pid 16257  lifecycle=resumed  foreground=com.alexzamfir.anta  awake=yes  locked=?  ime=down  screen=1320x2868 @480dpi (440 x 956 dp)  driver=agent  run.log=yes  dtd=ws://…  vm=http://…` |
| `doctor [--fix] [--json]` | `qa doctor` | see below |
| `boot [--sim N] [--avd N] [--cold] [--phone]` | `qa boot --sim "iPhone 17 Pro"` | `booting iPhone 17 Pro (A8642AB6-…)…` then `ready: A8642AB6-…  iPhone 17 Pro (iOS 26.2)`; `--avd`, `--cold`, `--phone` are the Android path |
| `run [--fresh] [--seed F] [--setting K=V] [--define K=V] [--no-qa] [--no-driver]` | `qa run --fresh --seed tool/qa/fixtures/basic.json` | `pid=14023  log=…/build/qa/run.log` / `dtd=ws://…` / `vm=http://…` then the three `[qa]` lines — 27–62 s on the simulator, 27–44 s on macOS; a cold Android build gets up to 8 minutes with a `still waiting for flutter run (40 s): …` heartbeat every 20 s |
| `relaunch [--fresh] [--seed F] [--setting K=V]` | `qa relaunch --fresh --seed tool/qa/fixtures/basic.json` | `launched: xcrun simctl launch com.alexzamfir.anta (vm-service-port 51615)` / `vm=http://127.0.0.1:51615/  (no DTD after a bare launch …)` / `agent: iOS  1320x2868 @3.0x  lifecycle=resumed  semantics=on  textField=none  qa=qa` then the `[qa]` lines — 1.9–2.5 s |
| `launch` | `qa launch --wait Folders` | brings a running app to the front, or starts it like `relaunch` without markers |
| `attach` | `qa attach` | `flutter attach` against the running app: DTD + VM URIs again |
| `stop` / `kill-run` | `qa kill-run` | `killed run pid 14023` then `forgot the URIs recorded for <device> (they died with the run — …)` — only when the recorded URI is the run's own DDS proxy; a URI a later `relaunch` recorded is kept (`kept the VM URI for <device> …`). A device app stays up; a desktop app started by that run dies with it |
| `dtd [--vm]` | `qa dtd` | `ws://127.0.0.1:51233/FFsxRyTXm7w=`; after a bare `relaunch` there is no DTD and it says so (`--vm` still prints the VM URI) |
| `agent [info \| <op> [json]]` | `qa agent info` | `iOS  1320x2868 @3.0x  lifecycle=resumed  semantics=on  textField=none  qa=qa  (19 ms round trip, protocol v1, up 515.3 s)` then `documents: …` and the `[qa]` lines |
| `agent window ['{json}']` (macOS, debug builds) | `qa agent window '{"action":"close"}' -d macos` | the native window's numbers in points from the content's top left — the three buttons' frames, `leadingInset`, `visible`, the app's open windows by class — and with `x` and `y` what AppKit's own hit test answers there. `action` first does one of: `click` (through AppKit's event queue, `count` times; a `tap` starts in Flutter and proves nothing about what the window lets through), `key` (⌘ and the key `name`, ⌃ with `control`: a menu shortcut), `close` (what the close button does; answers once the window is hidden or fails after 8 s; in the phone layout it ends the app), `show` (the way back that is not the Dock's: send it before a step that needs a frame, since a covered window reports `lifecycle=hidden` and stops drawing), `cancel-panel` (cancels an open file panel) |
| `shot [name] [--scale F] [--full] [--via native\|agent]` | `qa shot home` | `…/build/qa/shots/20260916_205807_home.png` — native `simctl` capture on iOS (0.45 s, includes the status bar), the agent's render on macOS (0.4 s, Flutter view only); `adb screencap` on Android |
| `dump [--all] [--json] [--cached]` | `qa dump` | see below; ends `14 node(s) of 23 (pass --all for the rest)  [agent]` |
| `tap <target> [--nth N]` | `qa tap "Search all notes"` | `tapped 1104,258  #9  Button  "Search all notes"  id=search-open  [1032,186][1176,330]  click` |
| `longpress <target> [--ms]` | `qa longpress "Injury notes"` | `long-pressed 640,2440 for 800ms  …` |
| `text <target>` | `qa text id:search-field` | the node's text |
| `wait <target> [--gone] [--timeout S]` | `qa wait id:search-field` | `found: #8  EditText  "Search all notes"  id=search-field  [216,219][1272,297]  click,focused`; a node in the tree but scrolled out counts (`(scrolled out of view)` is appended), `--gone` is satisfied only when no node matches at all (2026-10-23) |
| `scroll-to <target> [--max N] [--in T] [--up]` | `qa scroll-to "Warm-up protocol"` | `found after reveal: #32 …` when the node was in the tree (the app scrolled it on screen), else `found after 2 swipe(s): #32  View  "Warm-up protocol…"` |
| `type "<text>" [--enter] [--replace]` | `qa type "squat ăöü"` | `typed "squat ăöü"  → field: "squat ăöü" (caret 9)` |
| `key <name>` | `qa key back` | `sent back`; with nothing to pop: `sent back (nothing to pop — already at the root route, so the app was left running)`. Chords work on the agent path: `key meta+z`, `key ctrl+shift+z`, `key shift+tab`. `key enter` is the focused field's own action, and a line break in the note editor and in a plain multiline field |
| `swipe <dir> [--from x,y] [--dist px] [--ms N]` | `qa swipe up` | `swiped up: 660,1434 -> 660,48 (300ms)` |
| `look [name] [--all] [--scale F] [--full] [--via]` | `qa look root` | the annotated PNG path, then the dump lines, then `14 node(s) marked; orange = tappable, blue = text field, green = scrollable` |
| `expect <target>… [--absent T]… [--timeout S]` | `qa expect id:search-open Training --absent Rename` | `ok  present  "id:search-open"` per target (`ok  present  "id:fasting-extra-days"  (scrolled out of view)` for a node in the tree but off its viewport); `--absent` fails as `unexpected "x" is present (scrolled out of view)` when the node is merely scrolled away, and does not find a text inside a resource id (`--absent None` passes beside `id=filter-saved-chip-none`); exit 2 with `2 expectation(s) failed after 5s:` + the misses + the screen listing |
| `drag <from> <to> [--hold ms] [--ms N]` | `qa drag "Week 1" "Inbox"` | `dragged 660,1200 -> 660,976  #19 …  onto  #17 …` (press, hold 600 ms, move over 400 ms — a reorder needs the hold; agent path) |
| `clear` | `qa clear` | `cleared the focused field` (agent path) |
| `reload [--timeout S]` / `restart` | `qa reload --wait "New label"` | `reloaded in 253 ms: Reloaded 0 libraries in 75ms (…)` / `restarted in 1046 ms: Restarted application in 984ms.` — needs the live `flutter run` from `qa run` |
| `perf start\|stop\|read [--json]` | `qa perf stop` | `frames=122 over 2414 ms  jank=0 (build or raster over 16.7 ms)` then one line each for build, raster, total (p50/p90/max ms) |
| `steps <line>… [--file F] [--keep-going]` | `qa steps 'tap "Training"' 'key back'` | `[1/2] tap "Training"` then the verb's output, indented; `{{today+N}}`-style placeholders resolve first |
| `flows <dir>[/<flow>] [--keep-going] [--list] [--prelude]` | `qa flows calendar` | `=== prelude: _prelude.txt` once, then `=== flow 1/26: 00_open.txt` … `=== 00_open.txt: ok in 755 ms` per file, then `flows: all 26 passed`; `_*.txt` are skipped; a single `<dir>/<flow>` gets the prelude only when it is the suite's first flow or with `--prelude` |
| `pass <suite>[/<flow>] [--only F]… [--shard i/n] [--no-reseed] [--stop-on-fail] [--json P] [--label T]` | `qa pass calendar --only 19_fasting_schedule -d emulator-5558` | one `ok|FAIL  <flow>  <ms>  [step N: <line> — <message>]` line per flow, then `pass: 1/1 green in 18.9 s on emulator-5558 — report …\build\qa\pass\calendar_20261023_165335_emulator-5556\report.json` and the per-verb table; exit 0/2/3 (2026-10-23) |
| `pass --summary R` / `pass --merge A B…` | `qa pass --summary build/qa/pass/latest.json` | the same table from a saved report; `--merge` writes `<suite>_<stamp>_merged.json` under `build/qa/pass/` and warns when the shards do not cover the suite |
| `build [--define K=V]… [--no-driver] [--force]` | `qa build` | `built …\build\app\outputs\flutter-apk\app-debug.apk (245 MB) in 12 s at 39b0c7d (dirty tree)` → `build/qa/apk.json`; refused while a `qa run` is alive |
| `install [--apk P]` | `qa install -d emulator-5558` | `adb -s emulator-5558 install -r -t …\app-debug.apk` / `installed in 2588 ms` then one launch and a stop → `installed_emulator-5558.json` |
| `fleet create [--count N] [--force] [--retune]` | `qa fleet create` | `fleet: 3 AVD(s) in C:\Users\…\.android\avd (this host runs 3 at once on 24 threads)` / `exists: anta_qa_1 — matches the fleet spec` / `created: anta_qa_3 — system-images;android-36;google_apis_playstore;x86_64, pixel_9_pro, fleet spec written (0 s)` |
| `fleet boot <name\|N>… \| --all [--no-affinity]` | `qa fleet boot anta_qa_3` | `affinity: pinning to 0xFFFF — P-cores of 16 cores / 24 threads` / `[anta_qa_3] starting on emulator-5560 (pid 26812, log …\emulator_anta_qa_3.log)` / `ready: anta_qa_3 emulator-5560 pinned=0xFFFF (booted in 16.4 s)` |
| `fleet status [--json]` | `qa fleet status` | `anta_qa_1   emulator-5556   device        app installed 39b0c7d+dirty 2026-10-23 16:52  qemu 11712 affinity=0xFFFF` per AVD, the owner's as `owner  Pixel_9_Pro  running (qemu 19584)  — not the fleet's; never acted on`, then the `build:` line |
| `fleet stop <name\|N>… \| --all` | `qa fleet stop anta_qa_3` | `stopped: anta_qa_3 (emulator-5560) in 3.5 s`; `qa: "Pixel_9_Pro" is not a fleet AVD — … qa fleet never acts on any other emulator` (exit 1, no adb call) |
| `fleet install [--build]` | `qa fleet install --build` | `[emulator-5558] adb -s emulator-5558 install -r -t …` / `[emulator-5558] installed in 2588 ms` … `emulator-5558  anta_qa_2  installed in 10.1 s`; devices already current print `current: installed …` |
| `fleet pass <suite> [--devices a,b] [--label T] [--stop-on-fail]` | `qa fleet pass calendar` | each shard's `=== flow` lines prefixed `[emulator-5556]`, the merged table, `pass: 25/26 green in 269.9 s on emulator-5556, emulator-5558, emulator-5560 — report …\build\qa\pass\calendar_20261023_180606_626_fleet\report.json`, the verb table, then `per device:` with each shard's wall time and exit |
| `set k=v…` | `qa set theme=dark locale=de text-scale=2.0` | `set  text-scale=2.0  locale=de  theme=dark` |
| `move-event "<title>" --minutes N` | `qa move-event "Lifting session" --minutes 60` | `move-event  "Lifting session"  +60 min  starts at minute 1140  id=qa-event-weekly-lift` — the agent's `move-event` op, the save the event editor makes; a timed event of the account's own, the only one of its title, kept inside its day |
| `drain [--expect held\|plain]` | `qa -d emulator-5558 drain --expect held` | `drain  pushed 2  pulled 1  calls 2` — the agent's `drain` op: `SyncEngine.pushNow()`, everything the outbox holds sent now with nothing pulled first (the run a leave or a share switch makes, on demand; it runs under the manual cadence too). `--expect held`: the push met a note version it had not seen, merged it and pushed again (`pulled ≥ 1`, `calls ≥ 2`, `pushed ≥ 1`); `--expect plain`: nothing merged (`pulled 0`). A skip or a failure prints `skipped: <name>` / `failed: <name>` and fails the step (exit 2); a build without cloud is a usage error; waits up to 90 s behind a run in flight |
| `kill-app` | `qa -d emulator-5558 kill-app` | `kill-app: process 4663 ended (kill -9); alarms and work kept` — Android: sent home, then `run-as … kill -9`, which the platform records as a process killed by signal, as its own reclaim is; never a force-stop, which cancels alarms and WorkManager's work. **Not `am kill`**: that is recorded as "requested by the user", and WorkManager's next start reads it as a force-stop — it stops the job it was started for and schedules its work again (`WM-ForceStopRunnable: Application was force-stopped, rescheduling`, API 36, 2026-11-13); the verb falls back to it only on a build that is not debuggable, and says so. `kill-app: not running` when there is no process; exit 3 if it survives |
| `work [--raw] [--expect none\|scheduled] [--run [--await <ending>] [--timeout S]]` | `qa -d emulator-5558 work --run --await read` | `work: 1 scheduled  #7 earliest=+11h59m49s551ms constraints=TIMING_DELAY CONNECTIVITY FLEXIBILITY` (or `work: none`) from `dumpsys jobscheduler <package>`; `--raw` first prints the package's job blocks and every other line naming it, unparsed — API 36 heads WorkManager's job `JOB androidx.work.systemjobscheduler:u0a217/7: bff8282 @androidx.work.systemjobscheduler@com.alexzamfir.anta/…SystemJobService` (the namespace before the uid, no `#`), which the first parser read as no job at all. `--run` adds `work: ran #7  Running job [FORCED]` (`cmd jobscheduler run -f -n <namespace> <package> <id>`) and `--await` the line the shared check logged as it ended — `work: the check ended: read` (the run without the app), `forwarded` (the app's own isolate), `notWanted`, `cut`, … — exit 2 on another ending or none within the timeout (120 s) |
| `armed [--tier reminder\|alarm] [--capture NAME] [--expect none\|some\|same:NAME\|shifted:NAME:SECONDS]` | `qa -d emulator-5558 armed --tier alarm --expect shifted:alarm:3600` | `armed: reminder=2026-11-16T15:50 2026-11-19T15:50  alarm=2026-11-16T15:30` — the app's pending alarms in `dumpsys alarm`, in UTC, by tier (the notification plugin's receiver, the alarm fork's); works with the app's process dead. `--capture` keeps the instants for a later step of the same `steps`/`pass` process; `shifted` compares instant by instant from the soonest over what both reads hold. It tells tiers, not events: a flow that asserts on it keeps one event's alerts armed on that guest |
| `platform-alerts [--cancel] [--native]` | `qa -d emulator-5558 platform-alerts --native` | `platform-alerts: 0 held` then `platform-alerts: the alarm fork stopped all, the notifications plugin cancelled all` — the alert tier's own list of what the platform holds (each entry's database, event, alert, mode and fire time, whatever database its payload names); `--cancel` cancels those; `--native` empties the plugins' own stores (the alarm fork's stop-all, the notifications plugin's cancel-all), which reaches an entry a QA reset orphaned and `armed` still shows (recovery.md). Both acting flags refuse anything but a fleet guest |
| `log [--lines N] [--all]` (alias `logcat`) | `qa log --lines 40` | logcat on Android; the simulator's unified log (~1 s, last 10 min) on iOS; the app's stdout (`build/qa/app.log`) on macOS |
| `errors [--lines N] [--all] [--clear]` | `qa errors` | `no errors in …/run.log` / `no errors in simulator log` / `no errors in agent` — the last is the app's own `FlutterError.onError` buffer, which only the driver build has |
| `build-exe` | `qa build-exe` | `…/build/qa/qa  (2327 ms)` |
| `wake`, `unphone` | | Android only; `qa wake -d ios` exits 1 saying so |

### The Mac's verbs (2026-12-25)

For the desktop build alone (`-d macos` on every one): a phone has no pointer and no window, and answers these with exit 1 and "is not available on …". Each takes the acting verbs' flags, except beside `--quits`. The output column is the shape of the line the tool prints: the points are examples, and `…` stands for the target's dump line. The suite that uses them is `qa pass mac -d macos` (`tool/qa/flows/mac/`; about ten seconds a flow).

| Verb | Example | Output |
| --- | --- | --- |
| `click <target> [--secondary] [--double] [--mod K+K] [--nth N]` | `qa click id:sidebar-notes --secondary -d macos` | `secondary clicked 164,212  …` (`cmd+shift double clicked …` with all three) — a mouse pointer that starts inside Flutter; `--mod` holds `cmd`, `shift`, `alt`, `ctrl`. A plain click is what `tap` does on the Mac |
| `hover <target>` | `qa hover id:sidebar-calendar -d macos` | `hovering 164,260  …` — the mouse is moved onto the target and left there |
| `wheel <target> [--dy N] [--dx N]` | `qa wheel id:shell-content --dy=-300 -d macos` | `wheel dx=0 dy=-300 over 780,420  …` — points; a positive `--dy` scrolls down the content, 300 when neither is given |
| `window` | `qa window -d macos` | `window: visible  1280x800  leadingInset=79.0` — `hidden` after a close, `, not key` when another window has the keys, `  full screen` there; the size is the content's, in points |
| `window show`, `window close` | `qa window close -d macos` | the same line, and exit 2 when the window is still hidden after `show` or still visible after `close`. `close` is what the red button does: Dart writes, the window hides, the app stays up. `show` is the way back that is not the Dock's, and goes before any step that needs a frame: a hidden or covered window reports `lifecycle=hidden` and stops drawing |
| `window reopen` | `qa window reopen -d macos` | the same line, and exit 2 when the window is not visible 5 s later. What a click on the Dock's icon sends: it brings back a closed or a minimised window, and changes nothing on the screen |
| `window … [--expect hidden\|visible] [--inset N] [--timeout N]` | `qa window key cmd+m --expect hidden -d macos` | the same line; exit 2 with `the window is not hidden after 5s` when it does not come to that. Beside any action, or alone: `menu --choose` and a command change the window a moment later. In the Dock counts as hidden; `--inset 79` is a window with its three buttons, `--inset 0` full screen |
| `window size <WxH>` | `qa window size 700x480 -d macos` | the same line; exit 3 with `asked for 700x480 and got …` when the screen is too small or the size is under the window's least |
| `window key <chord> [--hold MS] [--quits]` | `qa window key cmd+w -d macos` | `sent cmd+w  window: hidden  1280x800  leadingInset=79.0` — through AppKit's event queue, as a real key arrives (a menu shortcut, Esc in a panel), where plain `key` starts inside Flutter and proves less. `--hold 1000` keeps it down for a second, repeating every 80 ms after the first 400. With `--quits` the key is meant to end the app: `sent cmd+q: the app has quit`, or exit 2 when it is still up 15 s later ("does it ask something?"). A chord's key may be a letter, a digit or one of `,` `.` `-` `=` `[` `]`, and `cmd++` is `cmd+shift+=` |
| `window click <target> [--mod K+K] [--nth N]` | `qa window click id:unsaved-keep-editing -d macos` | `clicked 640,512 through AppKit  …`, then the window's line (`control clicked …` with `--mod control`, the click the window turns into a secondary one) — what proves that the window lets a click through, and it refuses a hidden window. A tap goes through Flutter and cannot tell that a control lies under the window's own buttons: a real click there closed the window (2026-12-26) |
| `menu [<title>] [--is "<line>"] [--has "<item>"]… [--choose "<item>"] [--timeout N]` | `qa menu Go --has "*Back ⌘[" -d macos` | `Go: Back ⌘[ · Forward ⌘] \| *Today ⌘T · …` — AppKit's own menu bar, every menu or the one named: ` · ` between items, ` \| ` at a separator, `*` before an item that can be chosen, `✓` before a checked one, then its title and keys, a submenu's items in `▸ (…)`. `--is` compares the whole line and `--has` one item word for word, re-checking for `--timeout` seconds (5), exit 2 with what it reads instead; `--choose` picks an item by title as a click does (exit 2 while it is disabled), for the items with no shortcut, and `"Submenu ▸ Item"` one inside a submenu |
| `tap <target> --quits` | `qa tap id:unsaved-discard --quits -d macos` | `tapped 812,540  …: the app has quit`; exit 2 when it stays. Beside `--quits` no `--wait`, `--wait-gone`, `--wait-timeout`, `--settle`, `--shot` or `--dump`: nothing is left to ask |
| `errors --strict` | `qa errors --strict -d macos` | as `errors`, and exit 2 when the app's own error buffer holds a line that is not known noise; the logs are printed and not judged. The buffer dies with the process, so it is asked before a relaunch or a quit — the `mac` suite's lint demands it there and at each flow's end. Any platform |
| `run`, `relaunch`, `launch`, `pass` `--[no-]phone-layout` | `qa run --phone-layout -d macos` | the Mac build in the phone's layout for that launch (on `pass`, for every launch of it); without the flag `ANTA_PHONE_LAYOUT` decides, and on `pass` first the suite's `layout=mac\|phone`. A pass reads the layout in force from the agent and stops on the wrong one |

In a suite's `_suite.txt`, `platform=macos` (or `platform=<flow>: android,ios` for one flow) says where it runs: a flow that is not for the device is recorded as not here (`summary.notHere` in the report), never as green.

### Reading `doctor`

Real output, iPhone 17 Pro Max simulator, 2026-09-16:

```
ok    xcrun                   /usr/bin/xcrun present
ok    simulator               iPhone 17 Pro Max (iOS 26.2) booted
ok    app installed           ~/Library/Developer/CoreSimulator/Devices/B57A8680-…/data/Containers/Bundle/Application/C0B007D5-…/Runner.app
ok    app running             pid 16257, lifecycle resumed
ok    agent                   answered in 1 ms  iOS  1320x2868 @3.0x  lifecycle=resumed  semantics=on  textField=none  qa=qa
ok    host run state          run.pid 14023 is alive
ok    dtd                     ws://127.0.0.1:51233/FFsxRyTXm7w=
ok    qa.exe                  up to date
```

After the app quit under it, the same command said `warn  app running  no
process`, `FAIL  agent  cannot reach the VM service at ws://127.0.0.1:52186/ws:
Connection refused. The recorded run is gone … — run `qa relaunch`` and
`warn  host run state  run.pid names 18253, which is gone` — three lines that
together mean "relaunch, then `doctor --fix`". `qa=OFF (owner database!)` in
the agent line is a **FAIL**: the running build is not a QA build and is
reading the owner's data — `qa run` installs the right one. On Android the
list is the adb one (adb server, device, boot, awake, screen, app installed,
app running, uiautomator, /data space) plus an agent line that only matters
with `--via agent`.

### Targets

A target is one of:

- `#12` — the flat node index, resolved against **the cached dump**
  (`build/qa/last_dump.txt`) so the index still means the node you read;
- `123,456` — raw device pixels (physical, the same space the screenshots
  and the dump use), which costs no dump at all;
- `id:content` — a `Semantics.identifier` from
  `lib/constants/semantics_ids.dart` (the Android resource id; it never moves
  with the locale); `id:share-folder-unshare-*` matches by prefix, for a
  function-built id keyed by something minted on the device;
- anything else — a **label**, matched against content description (label +
  tooltip), then text (the value), then id, in three passes: exact,
  case-insensitive, case-insensitive substring. The first pass with any hit
  wins.

An ambiguous label exits 2 and lists the candidates with the `--nth N`
(0-based) that picks each one; a negative N counts from the end
(`--nth=-1`, with the `=`, is the last match — for a row that follows a
summary naming its title only some days, such as a calendar day's marker,
which names the bars it draws and says "+2" for the rest). **`wait` on an ambiguous label exits 2 at
once** rather than polling: `"All notes"` matches both `"All notes\n3"` and
`"Search all notes"` — wait for `id:drawer-all-notes` or `"All notes\n3"`
instead. A tap on a node that is not itself clickable retargets to the nearest
clickable ancestor and says so; a tap on a node the dump marked `hidden`
(scrolled out of view) exits 2 with `scroll-to it first`.

A label that matches nothing exits 2 **with the screen it looked at**:

```
qa: no node matches "Nothing here at all". on screen (com.alexzamfir.anta):
"Open navigation menu" | "Search all notes" | "Show menu" | "Folders" |
"All notes / 3" | "Recent" | "FOLDERS" | "Inbox / 0" |
"Money / Green label / 1" | "Training / Blue label / 2" | "New folder" |
"Import" | "3 folders"
```

### Reading a dump

`dump` prints `#index  Class  "content-desc"  text="…"  hint="…"  id=…
[l,t][r,b]  flags`, labelled/clickable/scrollable nodes only (`--all` adds the
rest, including off-screen `hidden` ones). Real output, simulator, QA build
seeded from `basic.json`:

```
#7  Button  "Open navigation menu"  [0,186][168,330]  click
#9  Button  "Search all notes"  id=search-open  [1032,186][1176,330]  click
#13  Scroll  [0,0][1320,2586]  scroll
#14  View  "All notes
3"  id=drawer-all-notes  [0,492][1320,639]  click
#18  View  "Money
Green label
1"  [0,1050][1320,1197]  click,long
#20  Button  "New folder"  id=create-folder  [12,2595][174,2757]  click
14 node(s) of 23 (pass --all for the rest)  [agent]
```

The class is a role derived from the semantics flags (`Button`, `EditText`,
`Switch`, `CheckBox`, `Scroll`, `Header`, `Image`, `View`), so it reads like
the Android dump; a text field shows its content as `text="…"` and its
placeholder as `hint="…"`. The `[agent]` tail says which layer produced it. On
Android's adb path the format is the uiautomator one from the earlier skill
version (`android.widget.Button`, `id=` from the resource id).

**Where the ids sit.** A tagged leaf control carries its id, its label and its
click flag on **one** node, because [`AutomationId`](../../../lib/widgets/automation_id.dart)
merges the pair. A tagged **container** — `editor-body`, `editor-toolbar`,
`label-picker` — keeps its own node above its children, so it shows as an
unlabelled `View` with only the id; `tap id:<name>` works either way.

### Reading a screenshot

`shot` prints one absolute path and nothing else. Read that path; the image
comes back as a picture. It is downscaled 0.5× by default so it costs fewer
tokens; pass `--full` when you need exact pixels. On iOS the native capture is
the default and shows the status bar and Dynamic Island; `--via agent` renders
only the Flutter view (what macOS always gets). Neither layer shows the soft
keyboard in a driver build — the agent owns text entry.
