# CLAUDE.md — ANTA

**ANTA** (Dart package `anta`, app id `com.alexzamfir.anta`) is an offline-first Flutter app for tracking the things you keep coming back to — training sessions, spending, appointments, and the notes around them. Folders and markdown notes are the substrate; the money ledger, the calendar and counters are built on top. It started as a training log, and that still sets the bar: capture must be fast and reliable in the middle of something else — no lost text, no layout shifts, minimal taps. When two designs are otherwise equal, pick the one that survives one-handed use.

Everything runs from `frontend/anta`. The on-disk `gym_notes` database directory is a load-bearing runtime path, not branding — never rename it.

## Which machine you are on

Read the `Platform` line of your environment before the first command; the app is developed on both machines and the same verbs exist on each.

- **`win32` — Windows 11.** PowerShell is the primary shell; the Bash tool is Git Bash. Wrappers: `tool\qa\qa.cmd`, `tool\release\release.cmd`. There is no `python`; never `perl -i` or `sed -i` — a `perl -i` once emptied an ARB; edit with Read/Edit/Write. Repo files are CRLF and Git Bash hides the `\r`: check with `tr -cd '\r' | wc -c` before any text surgery. `flutter run -d windows` needs the Visual Studio component "C++ ATL for latest v145 build tools". The Android emulator is `Pixel_9_Pro`; "Lost connection to device" means a degraded quick-boot snapshot — boot cold.
- **`darwin` — macOS.** zsh; wrappers `./tool/qa/qa`, `./tool/release/release`; `flutter run -d macos` and the iOS simulator are available. Release signing files (`android/key.properties`, `android/app/release-keystore.jks`) are gitignored and must be copied over from the machine that has them.

Android is the primary target; desktop builds are quick UI checks.

## Architecture — never bypass a layer

```
Page/Widget -> BLoC -> Service -> Repository -> DAO -> Drift (SQLite)
```

- BLoCs (`lib/bloc/`) stay thin: route events, hold loading/error state, delegate to services; sealed + `Equatable` where that is the local pattern.
- Services (`lib/services/`) own workflows; repositories (`lib/repositories/`) cache/stream over DAOs and invalidate after every write; DAOs (`lib/database/daos/`) own SQL, transactions, soft deletes, FTS and migrations.
- DI is `get_it` in `lib/core/di/injection.dart`. Constants live in `lib/constants/` — never magic values; a surface on the UI language reads `FormMetrics` / `RowMetrics` / `AppBarMetrics`, not the generic `AppSpacing` scale.
- `packages/re_editor/` and `packages/alarm/` are owned forks (upstream watched, not tracked); their rules load when you touch them.
- The two pages that carry the app: `lib/pages/optimized_folder_content_page.dart` (browser) and `optimized_note_editor_page.dart` (editor).

## Non-negotiable rules

- Every user-visible string goes through `AppLocalizations`: `app_en.arb`, `app_de.arb`, `app_ro.arb` together, then `flutter gen-l10n`, `untranslated.txt` empty.
- Never hand-edit generated files (`*.g.dart`, `app_localizations*.dart`).
- Drift schema changes need a migration; never reset user storage; DB-backed singletons follow the `DatabaseLifecycle` reset contract.
- Preserve data semantics: soft deletes, CRDT fields (`hlcTimestamp`, `deviceId`, `version`, `isDeleted`), positions, sort preferences, pinned counters, backup compatibility; global counter values use `noteId == ''`.
- Settings go through `SettingsService` + `SettingsKeys`, never raw `SharedPreferences` keys.
- Import/export UI only via `ImportExportBloc`; exports through `shareExport` (never `SharePlus` directly); `createX` stamps now, `importX` preserves; an archive version bump accepts the previous version.
- Comments carry the why, never the what: `///` on public members and on decisions a reader could not reconstruct; never narration, never a TODO left behind. No new markdown docs unless requested (a rework's design record counts as requested). Tests are welcome: new services, blocs and sheets ship with focused suites against fakes.
- Material 3, compact, touch-friendly, stable layouts; light/dark/system; en/de/ro.
- No new state-management, persistence or navigation patterns without a strong reason.
- Commit finished work without asking (owner, 2026-12-05). Finished means its gate is green: a review reads the commit afterwards, and its fixes are a commit of their own. Named paths only (no `-a`, no sweep, never a file an agent is still editing). The message is one plain line of at most 72 characters that says what changed, the way the log reads (`calendar: …`, `docs: …`, or a plain sentence), without a body; nothing in it says an AI tool was involved — no co-author trailer, no generated-with line, no session link. Then report the hash. A record written before that date may still say "do not commit — the owner commits": this rule replaces that sentence, and nothing else the record keeps for the owner (a signature, a deploy, a lettered decision).
- A feature or a rework runs on its own branch, with a GitHub issue before it and a pull request after it (owner, 2026-12-12; the steps are in `delegation`, "Branches, issues and pull requests"). Push that branch and open the issue and the pull request without asking; the owner merges. A small fix, a docs change and tooling go straight onto `main`. `main` is never pushed and nothing is force-pushed unless the owner says so. The repository is public: an issue or a pull request carries no personal data and, like a commit, nothing that says an AI tool was involved.

## Commands (from `frontend/anta`)

| Need | Run |
| --- | --- |
| Any Dart change | `dart analyze lib` (never `flutter analyze` on the whole workspace) |
| Tests | `flutter test --reporter failures-only` — the whole suite, in the foreground, one run at a time, never beside a QA `flutter run`; on Windows in the chunks `verify` §3 lists (one call outruns the 600 s cap) |
| ARB edit | `flutter gen-l10n`, then check `untranslated.txt` |
| Drift change | `dart run build_runner build` |
| Run the app | `flutter run` (Android), `flutter run -d windows` / `-d macos` |
| Device pass | `qa <verb>` through the wrapper for your OS (`qa-emulator` skill) |
| Release | `release build --arm64` / `install` / `symbolize` / `doctor` / `gen` / `clean` (`verify` skill) — never a bare `flutter build apk --release` or `flutter run --release` |

The gate for any change: analyze clean, whole suite green, gen-l10n when ARBs changed, must-not-change list re-read against the diff. It runs once on the tree that gets committed, by whoever edited it last; the one exception is a lead's small edit after an implementer's green run, which re-runs only what that edit can reach (`verify` §0).

## How work runs here — the budget

- **Model per job.** Fable at `high` effort leads: plans, design decisions, what a record decides, briefs and the reviews the owner names — it orchestrates and writes little, and the rest of a record arrives from the agents (`delegation`, "The split"). Opus is the workhorse that builds, reviews and audits: the `implementer`, `reviewer`, `designer`, `design-reviewer` and `auditor` agents, and the session that implements an approved plan with nothing left to decide (the `designer` judges a surface from real-font renders and returns one exact visual spec before the build; the `design-reviewer` checks the built surface against it in a fresh context). Sonnet runs only the mechanical work (QA passes, doc placement); Haiku explores. The tiers are named here and in the agent files without a version: which release each is, and its price, is one sentence in `delegation`. Each model has its own allowance — when one runs low, the `delegation` skill says what takes its place. The roster in `.claude/agents/` carries these; load `delegation` before spawning anything.
- **Read narrow.** A record or a feature doc is read by section: grep the heading, read that range. Many `references/` files keep one entry per line, and a line can run to 25 KB: a plain Grep for a term then prints "[Omitted long matching line]" in place of the text, and a shell `grep` prints all 25 KB. Find the entry in the file's Contents list, or list the entries with Grep `^.{0,160}` (`-o`, with line numbers), then Read that one line (`offset` its number, `limit` 1); for a term, take a window with `.{0,200}term.{0,200}` (`-o`) — a match over 500 characters is omitted as well. No file over ~300 lines is read end to end unless the task is to rewrite it. Command output follows the same rule: `--reporter failures-only`, a count or a `tail` rather than a listing.
- **One task, one context.** Every turn re-sends everything before it, and a long history is where details get lost. A session carries one slice or one question; at a boundary the commit and the record's status line carry the state, so when the next slice does not need this conversation, say that it runs cheaper and sharper from a fresh session and the record's "How to run this" — and that an unrelated task wants a fresh one too.
- **After a compaction, reload before acting.** The summary is not the source: invoke again the skills the task needs (each comes back cut to its first 5,000 tokens), read the record's section and its must-not-change list again from the file, and take what is committed from `git status` and `git log`. `.claude/hooks/compact-keep.txt` tells the summary what to keep and `.claude/hooks/after-compact.txt` is said to the session afterwards; a new kind of state worth keeping goes into the first.
- **Write it once, short.** Output costs five times input, and in the week to 2026-12-12 the records took nearly as much writing as `lib/`. Each fact has one home: the code and its tests say what was built; the commit line names the change; the pull request says what a feature did, in five to eight lines; the record keeps what none of those can — the decisions and their reasons, the must-not-change list, the status line, what was deferred; a `references/` file keeps the facts the next session needs. Nothing is retold in a second place, and a review finding reaches a record only when it changed a decision or a rule. A reply to the owner leads with the result and stops: what changed, the gate's line, what needs their decision, the hash, what is next — no plan restated, no tool call narrated, no agent report repeated.
- **One of each.** One mock (`ui-mock`); one implementer and one reviewer per slice (`ui-revamp`); no workflow unless the owner says "use a workflow"; `fable-max` only when the owner names it.
- **Bigger than a feature, a program.** A port to a new platform, an app-wide migration or a rollout over many areas runs from one program record on `main` with a workstream table (`program`): a read-only survey, the owner's decisions, workstreams that each own their files and take the usual issue, branch and pull request, one writer per tree, a second writer only in its own worktree. The session that leads a program builds nothing.
- **Commit at boundaries.** At each slice boundary, with the gate green, commit the slice and give the hash and a line on what is next; when the owner signals low usage, finish the step, commit it, write what is left into the record's Deferred section, and stop.
- **Confirm before a large build.** When a request's visible behaviour can be read two ways, state your reading in one line and get a yes before dispatching more than a small change.

## Skills — rules in `SKILL.md`, facts in `references/`

| Working on | Load |
| --- | --- |
| Browser, counters, settings, backup, import/export, navigation, search, sync — any area without its own skill | `anta-context` |
| Calendar, events, alerts | `calendar-events` (+ `calendar-ui` and `ui-language` for visuals) |
| Editor, markdown, preview, the re_editor fork | `markdown-engine` |
| Schema, DAOs, migrations, backup compatibility | `drift-migrations` |
| Any user-visible string | `l10n` |
| Any sheet, page, row, menu, dialog | `ui-language`; `ui-mock` for a mock; `ui-revamp` for a rework |
| Running the app on a device | `qa-emulator` |
| Verifying, building, installing | `verify` |
| Dart/Flutter quality and performance | `flutter-principles` |
| Spawning agents, planning execution, a feature's branch, issue and pull request | `delegation` |
| Work over many sessions or many agents, a second session or worktree, running or writing a workflow | `program` (+ `delegation`) |

Path-scoped rules in `.claude/rules/` load themselves when you touch an area's files and name the skill to load. Read a skill's `references/` file only for the part the task needs.

## Docs

`docs/` holds design records and roadmaps; a status header says what shipped. The memory between sessions is the area skill's `references/` plus the docs — when a subsystem's behaviour changes materially, update both with the change: in its commit, or in the `docs:` commit that follows it at once. What a record takes and what it leaves to the code, the log and the pull request is "Write it once, short" above.

## Ask vs. act

Act without asking when the request is concrete and matches existing patterns. Ask only when a change would break persisted-data backward compatibility, change backup format semantics, or introduce a new architectural pattern.
