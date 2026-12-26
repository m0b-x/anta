---
name: verify
description: How to validate and run ANTA changes end-to-end - the gate every change passes (analyze, the whole test suite, gen-l10n), which generators to run per change type, and how to launch, drive or install the Flutter app on macOS or Windows. USE FOR - verifying a change works, running the app, a device pass, building a release, or installing to a device.
---

# Verifying Changes in ANTA

All commands run from the app root (`frontend/anta`): zsh on the owner's Mac, PowerShell on Windows (the `Platform` line of your environment says which). The Dart tools take the same verbs on both — `./tool/release/release` / `tool\release\release.cmd`, `./tool/qa/qa` / `tool\qa\qa.cmd`. Run **only what the change requires**, in this order.

## 0. The gate

A change is done when all of these hold; a rework's slice is done only when they hold (the `ui-revamp` skill):

1. `dart analyze lib` is clean — `dart analyze lib test` when tests changed; add `packages/re_editor/lib`, `packages/alarm/lib` or `tool test_driver` when those changed.
2. `flutter test --reporter failures-only` is green — the **whole** suite, not only the files you touched; quote its last line (`+N: All tests passed!`), or the chunks' count lines added up where it runs in chunks (§3 — on the Windows machine it no longer fits one call). **One `flutter test` at a time, in the foreground** (a background runner that hangs is never reaped, and the hook refuses one), and never while a QA `flutter run` is up: two Flutter processes race on `build/native_assets` and kill each other. The suite includes the golden matrix (`test/goldens/`): a visual change that is intended ends with `flutter test test/goldens --update-goldens` and a look at the rewritten PNGs.
3. If an ARB changed, `flutter gen-l10n` has run and `untranslated.txt` is empty.
4. If the change carried a must-not-change list, it was re-read against the diff.

**Once per tree.** The gate belongs to whoever edited the tree last, and it is not run twice on the same tree. An `implementer`'s report quotes analyze and the suite's count line — each chunk's line where it ran in chunks, so a skipped chunk shows — and the lead commits on that report when `git status` shows nothing but the files the report names. A lead that edits afterwards re-runs analyze, and then either the suites that cover the edited file — when nothing outside that file can see the edit: a private widget, a local constant, a comment, a string used in one place — or the whole suite again, when another file can see it: a shared widget, a public signature, a constant, an ARB key, a file a source-shape suite reads (`grep -rl readAsString test`). That narrow re-run is the one case where the committed tree did not see the whole suite in one piece; when in doubt it is the whole suite. Where the lead keeps the gate — a fix pass of several runs, parallel worktrees — the briefs say so and the agents run only the suites their diff touches. A green gate is the commit point (CLAUDE.md).

## 1. Regenerate (when applicable)

| If the change touched... | Run first |
| --- | --- |
| Drift tables / DAOs / migrations / DB annotations | `dart run build_runner build` (or `./tool/release/release gen`) |
| ARB files (`lib/l10n/*.arb`) | `flutter gen-l10n` — then check `untranslated.txt` for missing de/ro keys |
| The alarm fork's Kotlin | `cd android && ./gradlew :alarm:testDebugUnitTest` |
| The alarm fork's Dart | `cd packages/alarm && flutter test` |

## 2. Static analysis (always)

```zsh
dart analyze lib
```

This is the minimum bar for any Dart change. Also analyze `packages/re_editor/lib` if the fork was touched, and `packages/alarm/lib` for the alarm fork.

## 3. Tests

```zsh
flutter test --reporter failures-only                    # whole suite (some 20,000 tests, benchmarks skipped; 11–12 min on the Windows machine, where it runs as the chunks below); no progress lines — failures, what the tests themselves log, and the final count, so read the last line
flutter test test/goldens --update-goldens               # redraw the visual matrix after an intended visual change — this host's set only (`images/` on Windows, `images_macos/` on the Mac; `.claude/rules/tests.md`)
flutter test test/utils/markdown_money_syntax_test.dart  # single file
flutter test test/qa --plain-name "escaping"             # single case
flutter test --tags benchmark --run-skipped              # seeded-volume DB timings
```

**The whole suite in chunks.** On the Mac two calls do it (2026-12-25: everything but `test/widgets/` and `test/support/` in 2 min 20 s, then `test/widgets/` in 6 min 30 s; a hook refuses `flutter test` in the background). A foreground call is capped at 600 s and `test/widgets/` alone outruns it on the Windows machine: the call ends with exit 124 and no failure printed, which looks like a hang and is the cap. Wherever the single call ends that way, run these eight from `frontend/anta` in Git Bash, one at a time, each as `timeout 590 flutter test --reporter failures-only <chunk>`, and report the eight count lines added up as one figure with the skips:

1. `test/services/`
2. every other directory but widgets, services and support: `$(ls -d test/*/ | grep -v "^test/widgets/$\|^test/services/$\|^test/support/$" | tr '\n' ' ')`
3. the widget files without the editor page's, first third: `$(ls test/widgets/*_test.dart | grep -v optimized_note_editor_page_test | awk 'NR<=75')`
4. the same list with `awk 'NR>75 && NR<=150'`
5. the same list with `awk 'NR>150 && NR<=210'`
6. the same list with `awk 'NR>210'`
7. `test/widgets/optimized_note_editor_page_test.dart --name "^(?!a partner's note, read only)"`
8. the same file with `--name "a partner's note, read only"`

The cuts are by file count, not by time (269 files in chunks 3–6 on 2026-12-21, when the old last third was split in two; 229 on 2026-12-05): when a chunk nears 590 s, move its cut or split it again. Chunk 2 holds `test/firestore/rules_test.dart`, which wants port 8080 — never while the Firebase emulator suite of a cloud device pass is up. A single red in a chunk is rerun alone, that file only, before it is believed.

Tests are welcome (standing permission, 2026-08-16): new services, blocs and sheets ship with focused suites against fakes — `test/bloc/sync_bloc_test.dart` for a bloc, `test/widgets/event_look_sheet_test.dart` for a sheet. Known noise: a `sqlite3` lock crash is transient — rerun before investigating. The "moves the HLC" DAO tests flaked once from a precision bug in `HybridLogicalClock`, fixed 2026-09-22; if one flakes again suspect `hlc.dart`, not the test.

## 4. Run the app (behavioral verification)

```zsh
flutter run                      # Android is the primary target
flutter run -d macos             # desktop check on the Mac
flutter run -d windows           # desktop check on Windows (needs the ATL component below)
./tool/qa/qa <verb>              # a device pass against an isolated QA database
```

Hot reload with `r`, hot restart with `R` in the run console.

**The Windows build needs the Visual Studio component "C++ ATL for latest v145 build tools (x86 & x64)"** (`Microsoft.VisualStudio.Component.VC.ATL`), installed once on that machine. `flutter_local_notifications_windows` is an FFI plugin CMake compiles regardless of any Dart-side platform guard, and its `plugin.cpp` includes `atlbase.h`; without the component the build fails with `error C1083: Cannot open include file: 'atlbase.h'`.

**A device pass is not optional for UI work that changes layout, gestures or navigation, and it goes through the `qa-emulator` skill** — never `adb` or `xcrun simctl` by hand. It covers booting the headless emulator fleet or a simulator, building and installing the QA app once (`qa fleet install --build`), running a whole suite in one call against an isolated QA database (`qa fleet pass calendar`, `qa pass alerts -d …`; `qa run --fresh --seed …` with `-d macos` for the desktop build), reading the JSON report, screenshots, tapping and typing by semantics id through the in-app agent, the Dart MCP / Flutter Driver layer, and the trap list.

Release pipeline (`./tool/release/release` on macOS, `tool\release\release.cmd` on Windows):

```zsh
./tool/release/release build --arm64   # release APK (incremental; --clean for a cold build)
./tool/release/release install         # build for the attached phone's ABI + adb install
./tool/release/release symbolize       # read an obfuscated Dart stack trace with a build's kept symbols (--list, --build <n>, -i <file>)
./tool/release/release doctor          # keystore, Firebase config, adb, apksigner, the symbols archive, stale Gradle daemons
./tool/release/release gen [--watch]   # build_runner (+ gen-l10n)
./tool/release/release clean           # nuke build artifacts when builds misbehave
```

Release builds are refused without the gitignored `android/key.properties` + `android/app/release-keystore.jks` — a debug-signed APK cannot install over the release-signed app on the phone.

**A release APK only ever comes from the release tool.** Each build's version code is the UTC hour it started, `yyMMddHH` (`26120614`); the phone refuses a lower one than the installed app's, and `flutter run` / `flutter install` answer a refused install by **uninstalling the app, which wipes its data** (`android_device.dart`, `installApp`). So Gradle's `preReleaseBuild` refuses a release build whose version code is below the first stamp — a bare `flutter build apk --release` or `flutter run --release` fails there by design; pass `--build-number=<yyMMddHH in UTC>` for a throwaway, never work around the guard. After the build the tool checks the APK's signing certificate against `releaseCertificateSha256` (`tool/release/src/signing.dart`) and keeps the build's Dart symbols and R8 map in `release-symbols/<number>-<mmss>-<commit>[-dirty]/` (gitignored, per machine, never pruned; `doctor` warns above 2 GB) — a failed archive fails the run, so nothing reaches the phone without its symbols.

**After a `flutter pub upgrade`, the release build is part of the gate, and it runs cold.** The suite cannot see a plugin's Android side: on 2026-12-06 a lockfile refresh left every test green while the incremental build failed on `cannot find symbol … GoogleSignInPlugin` in `GeneratedPluginRegistrant.java` — Gradle had kept the bumped plugin's module stale. `release build --arm64 --clean` cured it (the tool now says so when an incremental APK step fails). The first `build_runner` run after a generator upgrade can also delete the generated `lib/l10n/app_localizations*.dart` and `untranslated.txt` once; `flutter gen-l10n` (or `release gen`) brings them back unchanged.

## What to check per feature area

- **Editor/preview changes**: type in a note, toggle preview/split, confirm no lost text, search highlighting alignment, and editor↔preview scroll mapping on toggle.
- **UI changes on the language** (any sheet, form, row, menu or dialog): the `ui-language` skill's test list — light and dark, en / de / ro, text scale 2.0, both phone sizes, the bottom-clearance test. For the calendar, also the saved device pass in `calendar-ui`. For the alarm page and the alert notifications, the alerts pass in `qa-emulator` ("The alerts pass": `qa pass alerts -d emulator-5556`, `qa pass alerts_pair -d emulator-5556` — the pass seeds through `relaunch`, never `qa run`).
- **Drift/migration changes**: launch with an existing database (never a wiped one) to prove the migration path; then create/edit data and hot-restart to prove persistence.
- **l10n changes**: switch app language between English, German, Romanian in settings and confirm the new strings render (no raw keys, plurals correct in Romanian).
- **Backup/import-export changes**: export, then re-import, and confirm timestamps/sort orders round-trip; verify an old-version backup still imports.
- **Multi-database changes**: switch databases in settings and confirm no stale singleton state (see the drift-migrations skill's `DatabaseLifecycle` contract).

## Notes

- Do not use `flutter analyze` on the whole workspace (platform shells add noise); `dart analyze lib` is the convention. Add `packages/re_editor/lib` when the fork changed, and `tool test_driver` when the QA harness changed.
