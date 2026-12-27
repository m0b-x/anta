---
name: qa-emulator
description: Drive the ANTA app on the Android emulator fleet, the iOS simulator or the macOS desktop build through the `tool/qa/qa` CLI, against an isolated QA database that never touches the owner's data. Load it for any device pass (`qa fleet pass SUITE` runs a whole suite in one call and writes a JSON report); for running the app to see a change working on a device; for screenshots and the accessibility dump; for tapping, typing, scrolling or waiting by semantics id; for reading runtime errors and device logs; for the saved calendar, browser, settings, vocabulary, alerts and sync passes with their seeds and flows; for booting, installing on and stopping the minimized fleet AVDs; and for proving an alarm is armed on Android. The wrapper is `./tool/qa/qa` on macOS and Git Bash, `tool\qa\qa.cmd` in PowerShell. Load together with anta-context, and with verify when the pass is part of a change's gate.
---

# QA device harness

**Five rules that hold even when the rest of this page is forgotten:**
1. Never drive `adb`, `emulator`, `avdmanager` or `xcrun simctl` by hand — every device call goes through the wrapper; the few sanctioned read-only queries are named where they apply (`references/alarm-evidence.md`, `references/traps.md`).
2. A seed goes in with `qa relaunch --fresh --seed …` — which is what `qa pass` does before every flow — never with `qa run`: `run` builds first, so a clock-relative seed (the alerts fixtures) comes out of the build already stale. After a `lib/` change the fleet path is `qa fleet install --build`, then the pass.
3. Never start a `flutter test` beside a QA `flutter run` or a `qa build`: two Flutter processes race on `build/native_assets` and kill each other. A pass itself runs no Flutter process, so `flutter test` can run beside `qa fleet pass`.
4. The fleet verbs act only on AVDs named `anta_qa_*`. The owner's windowed `Pixel_9_Pro` (`emulator-5554`) is never booted, stopped, seeded or wiped by a QA agent; no verb deletes an AVD, wipes data, clears or uninstalls the app. `ANTA_Personal` (`emulator-5680`) is the owner's signed-in sync device, hidden on a private adb server (port 5039) so the harness cannot see it — never set `ANDROID_ADB_SERVER_PORT`, never run its launcher, never install a QA build on it (one would cut its sync off).
5. Leave nothing behind, and never clean up by hand. End a pass by stopping the guest you used (`qa fleet stop anta_qa_N`; `--force` when it is hung or off adb; a `refused` means another pass holds it — leave it); `qa reap` returns the whole host to clean when it is yours alone or something failed (`--dry-run` shows what it would do). A guest nobody stops is stopped by the guard after thirty idle minutes. What to run for each failure: `references/recovery.md`.

One CLI drives whichever device is attached: a headless fleet emulator, the owner's emulator, an iOS simulator or the macOS desktop build. Run it from `frontend/anta`, through the wrapper:

```bash
./tool/qa/qa <verb> [args]        # macOS, Linux, Git Bash
tool\qa\qa.cmd <verb> [args]      # PowerShell / cmd
```

The wrapper's self-rebuild, the exit codes, the pass report and the fleet in detail: `references/harness-notes.md`. The design record with the measurements behind every default: `docs/qa-pass-rework.md`.

## Which device

`-d/--device` (or `ANTA_QA_DEVICE`) names the target; with neither, the sole attached device wins — a booted simulator or a usable adb device. With the fleet up there are several, so pass `-d emulator-5556` (or let `fleet pass` shard). The desktop app is never picked implicitly.

| `-d` value | Target |
| --- | --- |
| `emulator-5556`, `-5558`, `-5560` | the fleet AVDs `anta_qa_1..3` (`qa fleet status` lists them) |
| `macos` | the desktop build at `build/macos/Build/Products/Debug/ANTA.app` |
| `ios` | the one booted simulator |
| a simulator name (`"iPhone 17 Pro Max"`) or UDID | that simulator (must be booted — `qa boot --sim` otherwise) |
| `android` or a serial | that adb device |

## A pass in one call

```bash
q=./tool/qa/qa
$q fleet status                        # what is up, what carries which build, launches since boot
$q fleet boot 1                        # optional — a pass boots its own guest. ONE guest is the default: anta_qa_1 on emulator-5556 — windowed but minimized, no console window, P-core pinned; ≈ 16–20 s once booted before (--priority below makes its qemu yield to the owner's foreground; --keep-up for a guest you will drive by hand past the guard's thirty idle minutes)
$q fleet install --build               # build the QA driver APK once (≈ 10–40 s), install on every booted guest (≈ 3 s each)
$q pass calendar -d emulator-5556      # every calendar flow, a fresh seed before each: ≈ 6.6 min on a fresh guest when the suite had 26 flows, longer now — run it in the background (a worn guest took over 10 min, past a foreground tool call's cap)
$q pass browser -d emulator-5556       # the browser suite: ≈ 15 s
$q pass settings -d emulator-5556      # the settings suite: a fresh basic.json seed before each flow, no prelude (each starts on the folder root)
$q pass vocabulary -d emulator-5556    # the word lists, the list editor's two views and the suggestion bar in a note: 8 flows, a fresh vocabulary.json seed before each, no prelude: ≈ 2 min
$q pass charts -d emulator-5556        # the note charts: the list, a chart's page, the setup and its preview, the two doors: 7 flows, a fresh charts.json seed before each: ≈ 100 s; then `pass charts_large` (one flow over a 306 K-character note, with a `perf` line): ≈ 40 s (references/charts-pass.md)
$q pass alerts -d emulator-5556        # clock-relative suites run whole on one device (reseed=suite, shard=no): ≈ 4.5 min
$q pass sync -d emulator-5556          # the Sync section on a syncing database: the cloud-define build + a freshly started emulator suite (references/sync-pass.md): ≈ 45 s
$q pass sync_pair -d emulator-5556     # two guests on ONE account and one space (both booted, the cloud-define build on both, a freshly started emulator suite): a push held for a note version it had not seen, through the `drain` seam — 3 flows (references/sync-pass.md, "The sync_pair pass")
$q pass share -d emulator-5556         # two accounts on two guests (anta_qa_1 + anta_qa_2 booted, the same cloud-define build on both, a freshly started emulator suite — restarted, never reset, between passes): pair, share an event, a folder and a category, follow, un-share, then give, receive and stop through the share surfaces, the freshness checks, the folder flows, end the pair and delete an account — 27 flows (references/share-pass.md): ≈ 11 min
$q pass calendar --only 19_fasting_schedule -d emulator-5556   # one flow: reseed, prelude, the flow (a reseed=suite suite re-runs whole, never --only)
$q pass --summary build/qa/pass/<dir>/report.json              # reprint any report; --merge joins shard reports
$q pass --history calendar             # per flow over the newest twenty reports: runs, reds, recoveries, a flaky mark
$q fleet stop anta_qa_1                # the end of a pass: stop the guest you used (--force for a hung one; refused while another pass holds it)
$q reap                                # the whole host back to clean (--dry-run first to see what it would do)
```

**A pass looks after its guest.** On a fleet serial it boots the guest when it is not up, holds it while it runs (`fleet status`: `held by pass pid N`), and heals it once: after a device failure — a step that exited 3, a reseed that did not go in, a flow past its ceiling (360 s; `flow_ceiling=` in `_suite.txt`) — it probes the guest, and when the guest is the problem it keeps the first attempt's evidence, stops and boots the guest (≈ 20 s) and runs that flow again on a fresh seed, once per flow and twice per pass. A recovered flow is green and marked: `ok*` in the table, `pass: N/M green, K recovered`, one `recovery:` line each. When the fleet keeps failing the pass ends `stopped early: …` with exit 3 — a statement about the fleet, never a red about the app. The rules, the report keys and the guard: `references/recovery.md`.

A `pass` on a fleet guest recycles it first when it is worn — over 40 launches since its boot, or over 8 GiB on the GPU counter: a cold `fleet stop` + `fleet boot` of that guest, ≈ 20 s, announced before the first reseed and written into the report (`recycle{reason,ms}`; `--summary` prints `recycled in 24.0 s: …` under the `pass:` line, and the pass's wall time includes it); `--no-recycle` skips the whole check. A guest that does not come back ends the pass before any flow with exit 3 and the recipe (`fleet stop anta_qa_1 --force`, then boot it again). A lone guest wears faster than a sharded one (27 launches per calendar pass against ≈ 10), so the recycle is what keeps the one-guest calendar pass at ≈ 395 s instead of the 633 s a two-hour-old guest took.

**On a rework day** — when the owner asks for sharding ("shard it", "rework day", "fleet pass") — boot all three and shard; three guests are 12 of the 16 P-core threads, so never by default:

```bash
$q fleet boot --all                    # anta_qa_1..3, one at a time (≈ 1 min)
$q fleet install --build
$q fleet pass calendar                 # the suite sharded over the fleet: ≈ 2.5 min wall at 26 flows, one summary, one report
$q fleet pass browser
```

`pass` reseeds (`relaunch --fresh --seed <fixture>`) before every flow, runs the suite's `_prelude.txt` (the calendar's lands on the calendar page), keeps going after a red, captures a screenshot, the dump and the errors at a red flow's failing step, writes `report.json` after every flow (`"partial": true` until the end), and ends by leaving the device quiet — a seedless `relaunch --fresh` that cancels every alarm the seeds armed (`device left quiet (0 alarms armed)`; `--keep-state` skips it when you want the red flow's screen). Exit 0 all green (a recovered flow counts), 2 any red, 3 the pass could not finish (the device or the reseed failed before anything ran, the report is still partial, or it stopped early for the fleet), 130 after Ctrl+C — which still writes the report and leaves the device quiet. The report's keys and the directory layout: `references/harness-notes.md` "The pass and its report". A stale-build warning in the output means the installed APK predates a source change: `fleet install --build`, then run again.

A suite is a directory under `tool/qa/flows/`: `_suite.txt` (`fixture=`, `reseed=flow|suite|none`, `shard=yes|no`, `prelude=`), `_prelude.txt`, `_labels.txt` (the content labels its flows may still target by text) and the `NN_name.txt` flows. `test/qa/flows_lint_test.dart` rejects a `tap`/`wait`/`scroll-to`/`longpress`/`drag` target that is not an `id:`, `#N`, `x,y`, a `{{placeholder}}` label or an allow-listed content label, so every control a flow touches carries a `SemanticsIds` entry — and, since 2026-11-01, that every `id:` in any step or option (`--absent` included) names a `SemanticsIds` literal or the prefix of a function-built id (`_KnownIds`), so a retired id cannot pass as a vacuous `--absent`.

## Hand-driven loop

```bash
$q doctor                                     # first, whenever anything looks off (one line per check, --fix for the safe repairs)
$q -d emulator-5556 relaunch --fresh --seed tool/qa/fixtures/basic.json   # ≈ 5.5 s on a fleet device
$q -d emulator-5556 look 00_start             # ONE call: annotated screenshot (#N tags) + the dump lines
$q -d emulator-5556 tap id:search-open --wait id:search-field --shot 01_search
$q -d emulator-5556 type "squat ăöü"          # any Unicode through the agent
$q -d emulator-5556 expect id:search-field "squat ăöü" --absent "No results found"
$q -d emulator-5556 errors                    # run log + platform log + the app's own error buffer
```

`qa run --fresh --seed …` is still the path with a DTD for hot reload and the Dart MCP (`qa dtd`), and the only path on macOS and iOS; it builds and installs (≈ 1 min; minutes on Android) and holds the one `flutter run` slot. **First run on a fresh install**: markers need the app's documents directory, which `qa install` creates by launching once; on iOS do a plain `qa run` first (on macOS the running app's agent leaves them, so `run --fresh --seed` is enough by itself).

## Two driving layers

`--via auto|agent|native` (or `ANTA_QA_VIA`) chooses; `auto` is the in-app agent wherever it answers on the VM URI a launch recorded, and adb on Android when it does not (`state` prints `driver=agent (auto)` or `adb (auto)`). The agent lives in [`test_driver/qa_agent.dart`](../../../test_driver/qa_agent.dart) and speaks the JSON protocol in `tool/qa/src/agent_protocol.dart` (version 2: node ids and `reveal`) through Flutter Driver's `request_data`, so nothing about it ships in a normal build. A dump's labels and ids are the same on all platforms, so one step file drives all of them. A `--via native` written on one step of a flow holds for that step only — the overview's scrubber swipe needs a real touch.

Because the agent owns text entry (`TestTextInput`), a driver build never shows the soft keyboard; use `qa type`. The two layers side by side: `references/harness-notes.md`.

## Fold-proof targets

A node the framework keeps in the semantics tree but scrolled out of its viewport (`hidden` in the dump) counts as **present** for `expect` and `wait`, and `--absent`/`--gone` mean no node matches at all. `tap`, `longpress`, `drag` and `scroll-to` first ask the app to scroll such a node on screen (the `reveal` op, Flutter's `showOnScreen`), then act; `scroll-to` swipes only when the target is not in the tree at all (a list row beyond the cache extent). A node that is merely outside the screen rect without the flag (`offscreen` — a sheet still sliding in) does not count as present, so `wait` keeps polling. `--nth` numbers every match in traversal order, hidden ones included.

## Fast loop

The wall clock is not the expensive part; **your round trips are**. A whole suite is one call (`pass`); a screen under study is a few.

- **`steps` runs several verbs in one process**, sharing one device resolution, one agent connection and one dump cache; the first failure stops it (`--keep-going` runs on); a line that fails to parse is one failed step, not an abort. `steps --file flow.txt` is one flow; `pass` is the whole suite with the reseed and the report.
- **`look` is see-everything in one call**: dump + screenshot with every interesting node boxed and `#N`-tagged; then `tap "#14"`.
- **`expect` is a checklist in one call**; it re-checks for `--timeout` seconds and exits 2 listing every miss plus the screen it saw.
- **Act and verify in one call**: every acting verb takes `--wait`, `--wait-gone`, `--wait-timeout`, `--shot` and `--dump`. On the agent path an action settles for at most 150 ms (`agentSettleCapMs`, tuned from a pass's percentiles on 2026-10-23: 500 ms paid ≈ 180 s per pass for nothing), plus up to 800 ms more only while a route is still closing or a scrollable is still animating — so always follow an action with the `wait`/`expect` that names what you need; the explicit wait is the contract, the settle is not.
- **Shots inside a pass are stored full size** (a native capture, 228 ms) and `qa shot` alone at 0.5× (562 ms: the Dart-side resize is the cost; the smaller file reads back cheaper); `--scale`/`--full` always win.
- **`relaunch` is the reset** (≈ 4 s on the owner's emulator, ≈ 5.5 s on a pinned fleet device); `run` is the minute-long path with a DTD.
- **`reload`/`restart`** work on the `flutter run` behind `qa run` (POSIX only); on Windows use the Dart MCP.
- **`perf start|stop|read`** brackets a flow with frame timing from inside the app.
- **`#N` resolves against the dump you read**, per device (`build/qa/last_dump_<device>.txt`); `dump --cached` reprints it.
- **`doctor` first when anything looks off**; `--fix` applies only the safe repairs; its `fleet` line says which AVDs are up and pinned.

## Verbs, one line each

Flags, an example and the real output of each: `references/verbs.md`. Every acting verb also takes `--wait`, `--wait-gone`, `--wait-timeout`, `--settle`, `--shot` and `--dump`.

- `pass <suite>[/<flow>] [--only F]… [--shard i/n] [--no-reseed] [--stop-on-fail] [--keep-state] [--flow-ceiling S] [--max-minutes M] [--json P] [--label T]` — a suite in one call with a report; `--summary R`, `--merge A B…`, `--history <suite> [--last N]`.
- `reap [--dry-run] [--force] [--prune]` — the host back to clean: the recorded run, every fleet guest without a live hold, orphaned emulator crash handlers, stale state files (`references/recovery.md`).
- `build [--define K=V]… [--no-driver] [--force]` — the QA driver APK once (`build/qa/apk.json`); refused beside a live `qa run`.
- `install [--apk P] [--grant]` — `adb install` + one launch on the selected device (`installed_<device>.json`); `--grant` adds the notification permission a pass needs.
- `fleet create|boot|status|stop|install|pass` — the minimized AVDs `anta_qa_N` (`references/harness-notes.md` "The fleet"); `boot --visible`, `boot --keep-up`, `stop` (refuses a held guest), `stop --force` (ends the pass on it), `pass --keep-state`, `pass --flow-ceiling S --max-minutes M`. `fleet boot` starts the guard (`fleet guard`, not a verb for people) and `fleet status` ends with its line.
- `devices`, `state`, `doctor [--fix]`, `boot [--avd N | --sim N] [--cold]` — the owner's emulator or a simulator, never the fleet.
- `run [--fresh] [--seed F] [--setting K=V] [--define K=V] [--[no-]phone-layout]`, `relaunch [--fresh] [--seed F] [--setting K=V] [--[no-]phone-layout]` (the flag is the Mac build's alone: it starts it in the phone's layout, `ANTA_PHONE_LAYOUT=1`, for that launch; without it the app inherits the shell's variable, which is how a whole pass keeps one layout), `launch`, `attach`, `stop`, `kill-run`, `dtd`, `agent [info|<op>]`.
- `shot`, `dump [--all] [--json] [--cached]`, `look`, `expect`, `wait [--gone] [--timeout S]`, `text`.
- `tap`, `longpress`, `scroll-to [--in T] [--up] [--max N]`, `type [--enter] [--replace]`, `key`, `swipe`, `drag [--hold ms]`, `clear`.
- On the Mac build alone (`-d macos` on every verb; `references/verbs.md`, "The Mac's verbs"): `click [--secondary] [--double] [--mod K+K]`, `hover`, `wheel [--dy N]`, `window` (its state), `window show|close`, `window size WxH`, `window key <chord> [--hold MS] [--quits]` and `window click <target>` — the last two through AppKit, as a real key and click arrive — and `tap <target> --quits`. The suite is `pass mac -d macos`; every flow of it ends in `errors --strict`, which also stands before each relaunch and quit.
- `flows <dir>[/<flow>] [--keep-going] [--prelude]` — the old runner without reseed or report (the prelude runs for a directory and for the first flow).
- `steps`, `reload`, `restart`, `perf`, `set k=v…` (text-scale, locale, theme, and `account=<sub>:<email>` — who the next emulator sign-in is), `log`, `errors [--clear]`, `build-exe`, `wake`, `unphone`.
- `share event|folder|category "<name>" [--off]` — shares a row of the QA database with the signed-in account's partner through the call the share switches make (the older flows' seam — flows 04g–04i use the surfaces themselves; a category by the name the calendar shows, a built-in's in the app's language); `text <target> --match <regex> --capture <name>` keeps a node's text for later steps, which write it as `{{var:<name>}}`; in a flow file a step may lead with `-d <serial>` and runs on that guest (`references/share-pass.md`).

## Never

- Never kill, wipe, cold-boot or restart the owner's emulator or a simulator out from under them; `boot` refuses when a device is already attached. `fleet stop` takes only `anta_qa_*` names and only what you booted in this run.
- Never `pm clear`, `uninstall`, delete app data, a simulator container or an AVD: they are not verbs here and must not be run by hand.
- Never edit the default database from a QA run — that is what `ANTA_QA` is for. The `agent` doctor line turns FAIL when a non-QA build is being driven.

## Top traps

The ones a pass hits most; all of them in `references/traps.md`.

- **A stale-build warning** at the top of a pass: the APK on the device predates a source change. `fleet install --build`, run again.
- **A fleet emulator that is uniformly slow** (first frame 9 s instead of 5, every tap half a second): its qemu is on the E-cores. `fleet boot` pins it; `fleet status` shows `affinity=0xFFFF`; an unpinned one is a `doctor` warn.
- **A fleet guest degrades with every app launch** (the emulator's host-GPU allocation grows ≈ 400 MB per launch; reseeds go from 5.6 s to 10 s in two hours; a guest hung at ≈ 130 launches with "detected a hanging thread 'QEMU2 main loop'" and a crash dialog that blocks its reboot). `pass` on a fleet guest, `fleet pass` and `fleet install` recycle a guest over 40 launches since its boot (`fleet status` shows `launches=`; the count follows the guest's `boot_id`, so a hand boot or a reboot resets it), `doctor` warns on it, and `fleet stop <name> --force` clears a hung fleet qemu that is no longer on adb. Measure on freshly booted guests, never on a fleet that has run for hours.
- **Every guest of a `fleet boot --all` hangs** (`fleet status` says `booting` for minutes, a second `fleet boot` says "not on adb and idle" for each): seen with several cold starts at once, on 2026-10-23 and right after the 2026-10-24 reboot. `fleet stop <name> --force` for each, then `fleet boot --all` again — the same guests booted in 16–20 s on the retry. The log's "detected a hanging thread" block is a previous crash's annotations, not this boot's (`references/traps.md`). Since 2026-10-24 `fleet boot --all` starts its guests one at a time; whether that removes the hang is still being observed (M3 in `docs/qa-pass-rework.md` §8.3).
- **The owner's emulator wears the same way** (the quick-boot snapshot and the GPU accounting degrade with every launch): its launches since boot are counted too, and `doctor` warns past 40 — the hygiene is the owner's: close the emulator, then `qa boot --avd Pixel_9_Pro --cold`, now and then (`boot` never restarts a running emulator, so the close comes first); never a QA agent's — nothing ever acts on it.
- **Never boot a fleet AVD with `-no-window`:** a windowless qemu keeps a host thread spinning at 100 % while the guest idles (1.2 cores at boot, 2.2 after hours), which doubled a pass's wall time; `fleet boot` opens a window and minimizes it (0.14 cores idle), `fleet status` says `window=minimized`, and `doctor` warns on a headless fleet qemu.
- **The calendar's bottom panel restores its mode about a second after the page opens**, overwriting a tap on "Upcoming" (an app race, `lib/widgets/calendar_bottom_panel.dart`): the calendar prelude ends with `tap id:panel-mode-day --settle 2000` to ride it out. A flow that taps a panel mode right after landing without that settle is flaky by design until the app fixes it.
- **`doctor` warns about markers left pending** (`qa_seed.json pending in the documents directory`): a non-QA build ignores them and the next QA launch would silently apply a stale seed.
- **One `flutter run` at a time.** `run` on a second device kills the first run's tool process. The fleet never needs `run`.
- **`relaunch` has no DTD**; hot reload and the Dart MCP need the `flutter run` from `qa run` (or `qa attach`).
- **A `wait` on an ambiguous label fails at once.** Prefer `id:` targets; the lint enforces it in saved flows.
- **A tap right after a dialog or sheet closes falls through** to whatever is underneath. Put a `wait` between them.
- **Typing goes through `TestTextInput`:** no soft keyboard, `type` refuses when no field is focused, `key enter` sends the field's own action — and writes the line break itself in the note editor and in a plain multiline field, where that action does nothing.
- **The agent cannot see native UI.** A permission prompt, a share sheet or the shade are invisible to `dump`; `shot --via native` shows them and `swipe … --via native` reaches them.
- **`--absent` on a `ListView.builder` row** beyond the cache extent passes because the row is not in the tree; scroll it into the cache extent first when absence must mean gone, not far away.
- **A v1 agent in the APK** fails a tap on a scrolled-out node with "installed agent is v1, this tool needs v2 — `qa build` then `qa install`".
- **`latest_<suite>.txt` after a sharded pass** points at the last shard until `fleet pass` (or `--merge`) writes the merged report.

The Windows emulator traps that never made it into the notes until 2026-10: `qa boot` can exit 3 with "refused to start: WHPX…" while the emulator boots fine (`qa devices` tells); "Lost connection to device" is a degraded quick-boot snapshot — cold boot (`qa boot --avd Pixel_9_Pro --cold`); an install that vanishes at boot is the snapshot's doing, not the app's; an R8 `classes.dex` lock is a stale Gradle daemon or an Explorer window on `build/`. The fleet AVDs boot cold every time, so none of these apply to them.

## References

| File | What it holds | Read it when |
| --- | --- | --- |
| [references/harness-notes.md](references/harness-notes.md) | the wrapper and the exit codes; "The pass and its report" (the JSON contract, the directory layout, the exit codes); "The fleet" (names, ports, boot flags, the pin, capacity); the `auto` driver choice; the two layers side by side; the one `flutter run` slot | you read a report, run or extend the fleet, or choose between the agent and adb |
| [references/verbs.md](references/verbs.md) | "Verbs": each verb's flags, an example and its real output; "Reading `doctor`", "Targets", "Reading a dump", "Reading a screenshot" | an output, an exit code or a target puzzles you; before writing a step file |
| [references/recovery.md](references/recovery.md) | symptom → what to run; `qa reap`; what a pass heals by itself (boot, hold, ceilings, one recovery), its lines, report keys and exit codes; the guard and its environment variables; the state files | anything failed, hung or was left behind; you read a report with `recovered`, `infra` or `stopped early`; you want a guest to stay up |
| [references/traps.md](references/traps.md) | every trap: shared, iOS simulator, macOS, Android, the fleet, the pass, the shade and the keyboard inset | a verb misbehaves on one platform, or the pass touches the shade, a tile or the keyboard |
| [references/calendar-pass.md](references/calendar-pass.md) | the calendar suite: its seed and placeholders, the prelude, the flows, `qa set`, the calendar's ids, the calendar traps | running, writing or fixing a calendar flow |
| [references/alerts-pass.md](references/alerts-pass.md) | the alerts suites: the two minute-relative fixtures, their flows, the alarm page's ids, seven device facts | running or fixing the alerts flows |
| [references/charts-pass.md](references/charts-pass.md) | the two note-charts suites: the fixtures and their date placeholders, the flows, the ids, what the large suite's `perf` line can and cannot say | running or fixing the charts flows |
| [references/sync-pass.md](references/sync-pass.md) | the sync suite: the emulator suite and the cloud-define build in order, its flows, how a flow tells "Up to date", the reset sign-out seam, what it does not cover, its traps | running or fixing the sync flows, or any device check of a database that syncs |
| [references/share-pass.md](references/share-pass.md) | the two-guest share suite: two accounts on two fleet guests, its flows, the `share` and `set account=` seams, a step on another guest (`-d`), `text --capture` and `{{var:…}}`, what it found and does not cover | running or fixing the share flows, any pass that drives two guests, or a device check of pairing or sharing |
| [references/alarm-evidence.md](references/alarm-evidence.md) | the sanctioned read-only queries, a passing `dumpsys alarm` entry, the PIN-lock recipe | proving an alarm is armed, or a ring behind a keyguard |
| [references/dart-mcp.md](references/dart-mcp.md) | `dtd connect`, runtime errors, hot reload, the widget tree, driver finders | driving the Dart MCP against a `qa run` |
| [references/isolation.md](references/isolation.md) | the QA database, the Firebase cut-off, log redaction, the `[qa]` lines, the marker files and the per-device files under `build/qa/` | a `--fresh` or `--seed` did not land, or you doubt the owner's data is safe |
| [references/secrets.md](references/secrets.md) | secrets and credentials files | before opening a Firebase config or a keystore, or sharing anything from `build/qa/` |
| [references/harness-context.md](references/harness-context.md) | the project context's QA lines: the defines, the Firebase cut-off, the markers, the driver and the agent | you change the app side of QA mode |
| [docs/qa-harness.md](../../../docs/qa-harness.md) | the harness's architecture and the history of the end-to-end passes | you change the harness itself |
| [docs/qa-pass-rework.md](../../../docs/qa-pass-rework.md) | the 2026-10-23 rework: decisions A–N, the measurements, each slice as built, the deferred list | you wonder why a default is what it is |
