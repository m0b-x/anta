---
name: program
description: How an effort bigger than one feature runs in ANTA - a port to a new platform, an app-wide migration, a rollout over many areas - from one program record with a workstream table, through a read-only survey, the owner's decisions, workstreams that own their files, one session per slice, builders side by side only in worktrees, and the saved workflows in .claude/workflows/. Load when the owner asks for work that will take many sessions or many agents, when planning or continuing a program, before running or writing a workflow, and before starting a second session or a worktree beside one that is working. Load together with delegation, which keeps the roster, the briefs and the budget; add ui-revamp when the workstreams are UI reworks.
---

# Programs

A feature fits one record and a few sessions (`delegation`, `ui-revamp`). A program does not, and what breaks at that size is the state, not the building: which session knows what, which stream owns a file, what the owner decided. So everything a second session needs is in the tree and on GitHub, never in a conversation, and every rule below serves that.

## 1. The program record

`docs/<program>-program.md` — the one file every session of the program starts from, read by section. In this order:

1. **How to run this** — what a session does first: the skills to load, "find your row in §6, switch to its branch, read that workstream's record". Under ten lines.
2. **Goal, non-goals, done** — the owner's ask in their words, what is out, and "done" as checks someone can run.
3. **Decisions** — `P1 … Pn`, owner-attributed and dated, asked as lettered options with the recommended one first; append-only (`P7 supersedes P2`).
4. **Survey** — the question, the areas, the date, and the findings that shaped the split. The tables themselves go into the workstream records they belong to, not here.
5. **Shared contracts** — what no workstream may change, the hot files (§3) and the numbers handed out centrally (schema versions, the next semantics-id block).
6. **Workstreams** — the table: id · scope (the paths it owns) · depends on · issue · branch · record · status · last hash. The single answer to "what is done" and "what can start".
7. **Open program-wide decisions**, then **Deferred**.

The status line under the title follows `ui-revamp` §1. **The record is edited on `main` only**, as `docs:` commits by the session that leads the program, when a workstream's status changes; a workstream's branch never touches it and keeps its own status in its own record. One writer per file is what keeps parallel branches free of conflicts, and the record is the file every branch would otherwise fight over.

Each workstream is a feature on the usual path (`delegation`, "Branches, issues and pull requests"): its issue, `feature/<issue>-<slug>`, its record when it runs to more than a couple of slices, its pull request, the owner's merge. The program adds one tracking issue whose checklist names the workstream issues.

## 2. Phases

Each ends in something committed, and the next one starts in a fresh session from the record.

1. **Survey** — read-only. The lead lists the areas (the map in `anta-context`; twelve at most, each a set of paths), writes the question and what counts as a finding, and sends one `auditor` per area in a single turn — or runs `/survey` when the owner says to use a workflow. One area first, to see what a table costs and whether it answers the question; then the rest. The lead's synthesis goes into §4 of the record and the unknowns become questions for the owner.
2. **Decide** — the lettered decisions, before any split: a split built on an undecided point is redone.
3. **Split** — into workstreams that own their paths: no file belongs to two. What several streams need (an interface, a platform gate, a DI registration, shared constants) comes first as a **seam workstream**, built alone and merged before the others branch. The table says which streams depend on which, and so which may run side by side.
4. **Build** — a workstream at a time per session, a slice at a time, by `ui-revamp` §2–§3 and `delegation`: gate, commit, review, push.
5. **Integrate** — after each merge: `main` pulled, the whole gate on `main`, the table updated. A stream still open takes `main` in by a merge, never a rebase (a pushed branch is not rewritten).
6. **Close** — the device pass on the integrated tree, the review the owner names, the status line.

## 3. What may run side by side

- **Readers share a tree**, as many as the question has areas (the harness runs up to 64 agents at once, a workflow 16). None of them runs `flutter test`, `flutter run`, a build or `build_runner`: two of those in one tree fight over `build/native_assets`.
- **One writer per tree.** A second writer gets its own worktree: an agent through `isolation: worktree`, a whole session through `claude --worktree <name>`. Both branch from the session's HEAD (`worktree.baseRef: head` in `.claude/settings.json` — the default is the remote's `main`, which lags the local one here) and both receive the gitignored Firebase config (`.worktreeinclude` at the repository root), so the tree compiles; it still needs `flutter pub get` and pays its first build. A session in a worktree switches to its workstream's branch first (`git switch -c feature/<issue>-<slug>`); an agent's work comes back as a patch (`delegation`, "Commits"). A worktree cut by hand with `git worktree add` gets no copied files. Proven on 2026-12-25 with an agent's worktree: it sat at the local HEAD, two commits ahead of the remote, under `.claude/worktrees/` at the repository root, with the Firebase config and without the signing files, and it was removed when the agent left it unchanged. **It starts at the repository root, not in `frontend/anta`**: a brief for a worktree agent says to `cd frontend/anta` first. Also proven that day, with two agents' worktrees, one at a time beside a builder in the main checkout: `flutter pub get`, `dart analyze`, focused suites and the whole golden directory inside one, and the hand-over — the agent writes `git diff --binary` to a file in the scratchpad, the lead runs `git apply` on the branch, then the whole suite there, which is where a fix that passed its own suites showed its one red. A worktree's first step is still `flutter pub get` and `dart analyze lib`, and each agent gets its own subdirectory of the scratchpad: they share it, and one's cleanup deleted another's files. Not yet proven: a macOS build inside one, and a whole session through `claude --worktree`.
- **Hot files have one writer in the whole program**, whatever the split: `pubspec.yaml` and its lock, the three ARBs and their generated classes, `lib/core/di/injection.dart`, the Drift tables with their `*.g.dart` and the schema version, the platform projects (`project.pbxproj`, a `Podfile`, a Gradle file), the goldens. A stream that needs one says so in its report; the change is made on the seam, or by the lead between two slices.
- **One device pass and one `flutter run` per machine**, and never beside a `flutter test` in the same tree.
- **Two writers is the ceiling** unless the owner names a higher one: the limit is the machine (every worktree is a full build, the suite takes every core) and the allowances, not the harness.

## 4. Sessions

- **One slice or one question per session.** It starts from what the SessionStart hook prints (the branch, the record that names it, a linked worktree, uncommitted files) and the record's "How to run this"; it ends with the commit, the status line, the push.
- **The session that leads a program does not build.** It surveys, decides with the owner, keeps the table and writes the briefs. Workstream sessions build, on the model `delegation` gives each shape of session.
- **Before anything runs unattended** — a workflow, a background agent, a long slice — its brief answers five things: what done looks like, how the agent checks its own work, what it may touch, what stops it (the turn cap, the scope) and who signs the result off. The first three are `delegation`'s brief; the last two are what a brief written for a supervised run forgets.
- **Sessions on one machine can message each other** (`SendMessage`, `ListAgents`). That is for "this stream is merged" and "I need a hot file", never where state is kept.
- **Compact or start fresh at a boundary**, never in mid-slice (`delegation`, "Context").

## 5. Workflows

Only on the owner's word, as before (`delegation`, "Budget rules"). A workflow fits fan-out whose shape is known in advance and whose units need no answer from the owner in between; where a stage needs a sign-off, the stages are separate workflows, a turn apart.

| Saved | Run as | Does |
| --- | --- | --- |
| `.claude/workflows/survey.js` | `/survey {"question": …, "areas": […]}` | one `auditor` per area and one coverage check; returns the tables, the areas that failed and the paths no area covered |

Writing one (`workflow-authoring` holds the API):

- Agents come from the roster through `agentType`, each with its `model` and `effort` written out: a workflow agent otherwise takes the session's model, Fable under a Fable lead.
- Every agent returns through a `schema`; `pipeline()` unless a stage needs all the results at once; a failed agent is named in the result, and `log()` says whatever was dropped or capped.
- Writers get `isolation: 'worktree'` and the hot-file rule of §3; readers get the no-Flutter-process rule in their prompt.
- No clock and no randomness in a script (they break resume): a date arrives through `args`.
- It gets a dry run in `.claude/hooks/workflows.test.js` (`node --test .claude/hooks`) before it is ever run for money, and its first real run is one item, not the list.
- Before running one, say what it will start — how many agents, on which models — and after it, keep the run id and the script path: a stopped run resumes from them.

Not configured, the owner's call: agent teams (experimental; teammates cost more than subagents), Ultracode, and the built-in `/batch`, which cuts a migration into worktree units with a pull request each — a program here runs from its record instead, with one pull request per workstream.
