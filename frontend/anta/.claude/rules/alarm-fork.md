---
paths:
  - "packages/alarm/**"
  - "tool/upstream/**"
---
# The alarm fork — loads when packages/alarm or its upstream tooling is touched

- `packages/alarm/` is an owned fork of the `alarm` plugin (base 5.13.2) carrying eleven patches and nothing else; upstream is watched, not tracked, and every cherry-pick is recorded in `docs/event-alerts-os-integration-roadmap.md` §2. The patch list and their reasons: `calendar-events/references/alarm-fork.md`.
- The Pigeon-generated bindings are untouched; a change goes into the Kotlin or the Dart side of a patch, never into generated code.
- After a Kotlin change: `cd android && ./gradlew :alarm:testDebugUnitTest` (on the Windows machine `AlarmStorageTest` and `BootReceiverTest` fail on a DataStore file rename whatever the change — read the compile tasks and `AlarmPluginTest` there). After a Dart change: `cd packages/alarm && flutter test`, and `dart analyze packages/alarm/lib`.
- `android/build.gradle` never applies the Kotlin Android plugin itself (Patch 11): AGP's built-in Kotlin or the Flutter Gradle plugin does, and Flutter finds such a line by its text, condition or not. After a change to that script, the same Gradle run, then count the `$$serializer` classes under `build/alarm` (15) — a lost serialization plugin compiles and fails on the phone.
- Only the Alarm tier of event alerts uses this plugin; a change here is verified with the alerts device pass (`qa flows alerts`, seeded with `qa relaunch`).
- `tool/upstream/alarm_pr.sh` builds the upstream PR for the first two patches; it refuses a real run while the copied `AlarmService.kt` still carries later patches — run it with `--dry-run` unless the owner asks for the PR.
